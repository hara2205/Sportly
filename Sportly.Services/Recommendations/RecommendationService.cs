using Microsoft.EntityFrameworkCore;
using Sportly.Model;
using Sportly.Services.Catalog;
using Sportly.Services.Database;

namespace Sportly.Services.Recommendations;

public sealed class RecommendationService(SportlyContext db, CourtService courts, ICurrentUser actor)
{
    public async Task<PageResult<LookupDto>> FavoritesAsync(BaseSearchObject page, CancellationToken ct)
    {
        int uid = actor.Id;
        return await (from f in db.FavoriteSports join s in db.Sports on f.SportId equals s.Id
            where f.UserId == uid && (page.Query == null || s.Name.Contains(page.Query))
            orderby s.Name,s.Id select new LookupDto { Id = s.Id, Name = s.Name }).PageAsync(page,ct);
    }

    public async Task SaveFavoritesAsync(FavoriteSportsRequest request, CancellationToken ct)
    {
        int uid = actor.Id;
        var ids = request.SportIds.Distinct().ToArray();
        await using var tx = await db.BeginCatalogAsync(ct);
        if (ids.Length != request.SportIds.Length || (ids.Length > 0 &&
            await db.Sports.CountAsync(s => ids.Contains(s.Id),ct) != ids.Length))
            throw new BusinessException("Odaberite postojeće sportove bez duplikata.");
        var previous = await db.FavoriteSports.Where(f => f.UserId == uid).ToListAsync(ct);
        db.RemoveRange(previous.Where(f => !ids.Contains(f.SportId)));
        foreach (var id in ids.Except(previous.Select(f => f.SportId)))
            db.Add(new FavoriteSport { UserId = uid, SportId = id });
        await db.SaveChangesAsync(ct);
        if (tx != null) await tx.CommitAsync(ct);
    }

    private async Task<Preferences> LoadAsync(CancellationToken ct)
    {
        int uid = actor.Id;
        var range = await db.Users.Where(u => u.Id == uid).Select(u => new { u.MinPrice,u.MaxPrice }).SingleAsync(ct);
        var favorites = await db.FavoriteSports.Where(f => f.UserId == uid).Select(f => f.SportId).ToListAsync(ct);
        var searches = await db.SearchEntries.Where(s => s.UserId == uid)
            .OrderByDescending(s => s.CreatedUtc).ThenByDescending(s => s.Id).Take(100)
            .Select(s => new SearchSignal(s.SportId,s.CityId,s.Query,s.MaxPrice,s.MinRating)).ToListAsync(ct);
        var bookings = await (from b in db.Bookings
            join t in db.TimeSlots on b.TimeSlotId equals t.Id
            join c in db.Courts on t.CourtId equals c.Id
            join center in db.Centers on c.CenterId equals center.Id
            where b.UserId == uid && (b.StatusId == BookingStates.Completed || b.StatusId == BookingStates.Confirmed)
            orderby b.CreatedUtc descending,b.Id descending
            select new BookingSignal(c.SportId,center.CityId,b.QuotedAmount)).Take(100).ToListAsync(ct);
        return new(favorites.ToHashSet(),range.MinPrice,range.MaxPrice,searches,bookings);
    }

    public async Task<RecommendationPage> GetAsync(CourtSearch search, CancellationToken ct)
    {
        var engine = new CosineRecommender(await LoadAsync(ct));
        var candidates = await courts.RecommendationCandidates(search).ToListAsync(ct);
        var scored = candidates.Select(engine.Score).Where(x => !engine.HasProfile || x.Reasons.Any(r => r.Feature != "rating" && r.Contribution > 0))
            .OrderByDescending(x => x.Similarity).ThenBy(x => x.Court.Id).ToList();
        var items = scored.Skip((search.Page-1)*search.PageSize).Take(search.PageSize).ToArray();
        string? guidance = scored.Count == 0 ? "Nema podudaranja. Pokušaj s drugim filterima."
            : !engine.HasProfile ? "Odaberi omiljene sportove ili pretraži terene za personalizovane preporuke." : null;
        return new(items,search.Page,search.PageSize,search.IncludeTotalCount ? scored.Count : null,engine.HasProfile,guidance);
    }
}
