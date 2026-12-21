using Mapster;
using Microsoft.EntityFrameworkCore;
using Sportly.Common.Services;
using Sportly.Model;
using Sportly.Services.Database;

namespace Sportly.Services.Catalog;

public sealed class CourtService(SportlyContext db, TypeAdapterConfig maps, ICurrentUser actor)
    : BaseCRUDService<Court,CourtDto,CourtSearch,CourtRequest,CourtRequest>(db,maps)
{
    protected override IQueryable<Court> Visible => Db.VisibleCourts(actor.IsAdmin).AsNoTracking();

    private IQueryable<Rate> Prices()
    {
        var today = DateOnly.FromDateTime(TimeZoneInfo.ConvertTimeFromUtc(DateTime.UtcNow, SarajevoClock.Zone));
        return Db.Rates.Where(r => r.ValidFrom <= today && (r.ValidUntil == null || r.ValidUntil > today));
    }

    private IQueryable<Rating> Ratings() =>
        from review in Db.Reviews
        join booking in Db.Bookings on review.BookingId equals booking.Id
        join slot in Db.TimeSlots on booking.TimeSlotId equals slot.Id
        where booking.StatusId == BookingStates.Completed
        select new Rating { CourtId = slot.CourtId, Value = review.Rating };

    private sealed class Rating { public int CourtId { get; set; } public int Value { get; set; } }

    protected override IQueryable<CourtDto> Project(IQueryable<Court> query)
    {
        var prices = Prices();
        var ratings = Ratings();
        return from c in query
               join center in Db.Centers on c.CenterId equals center.Id
               join city in Db.Cities on center.CityId equals city.Id
               join sport in Db.Sports on c.SportId equals sport.Id
               orderby c.Id descending
               select new CourtDto(c.Id, center.Id, center.Name, city.Id, city.Name, sport.Id, sport.Name,
                   c.Name, c.Description, c.Active,
                   prices.Where(r => r.CourtId == c.Id).Min(r => (decimal?)r.HourlyPrice),
                   ratings.Where(r => r.CourtId == c.Id).Average(r => (double?)r.Value),
                   Db.CourtPhotos.Where(p => p.CourtId == c.Id && p.IsPrimary).Select(p => (int?)p.Id).FirstOrDefault());
    }

    protected override IQueryable<Court> Filter(IQueryable<Court> q, CourtSearch s)
    {
        if (!string.IsNullOrWhiteSpace(s.Query)) q = q.Where(c => c.Name.Contains(s.Query.Trim()));
        if (s.CenterId.HasValue) q = q.Where(c => c.CenterId == s.CenterId);
        if (s.Active.HasValue) q = q.Where(c => c.Active == s.Active);
        if (s.SportId.HasValue) q = q.Where(c => c.SportId == s.SportId);
        if (s.CityId.HasValue) q = q.Where(c => Db.Centers.Any(x => x.Id == c.CenterId && x.CityId == s.CityId));
        if (s.MaxPrice.HasValue)
        {
            var prices = Prices();
            q = q.Where(c => prices.Any(r => r.CourtId == c.Id && r.HourlyPrice <= s.MaxPrice));
        }
        if (s.MinRating > 0)
        {
            var ratings = Ratings();
            q = q.Where(c => ratings.Where(r => r.CourtId == c.Id).Average(r => (double?)r.Value) >= (double?)s.MinRating);
        }
        return q;
    }

    internal IQueryable<CourtDto> RecommendationCandidates(CourtSearch search) =>
        Project(Filter(Db.VisibleCourts(false).AsNoTracking(), search));

    public async Task<PageResult<CourtDto>> SearchAsync(CourtSearch search, CancellationToken ct)
    {
        if (search.Page == 1 && (!string.IsNullOrWhiteSpace(search.Query) || search.SportId.HasValue ||
            search.CityId.HasValue || search.MaxPrice.HasValue || search.MinRating > 0))
        {
            if (search.CityId.HasValue && !await Db.Cities.AnyAsync(c => c.Id == search.CityId, ct) ||
                search.SportId.HasValue && !await Db.Sports.AnyAsync(s => s.Id == search.SportId, ct))
                throw new BusinessException("Grad ili sport ne postoji.");
            Db.SearchEntries.Add(new SearchEntry { UserId = actor.Id, CityId = search.CityId,
                SportId = search.SportId, Query = search.Query?.Trim(), MaxPrice = search.MaxPrice,
                MinRating = search.MinRating > 0 ? search.MinRating : null, CreatedUtc = DateTime.UtcNow });
            await Db.SaveChangesAsync(ct);
        }
        return await GetAllAsync(search, ct);
    }

    private async Task ValidateAsync(CourtRequest input, int id, CancellationToken ct)
    {
        input.Name = input.Name.Trim();
        input.Description = input.Description.Trim();
        if (input.Name.Length < 2) throw new BusinessException("Naziv mora imati najmanje dva znaka.");
        if (!await Db.Centers.AnyAsync(c => c.Id == input.CenterId && (!input.Active || c.Active), ct) ||
            !await Db.Sports.AnyAsync(s => s.Id == input.SportId, ct))
            throw new BusinessException("Provjerite sport i aktivnost odabranog centra.");
        if (await Set.AnyAsync(c => c.CenterId == input.CenterId && c.Name == input.Name && c.Id != id, ct))
            throw new ConflictException("Naziv terena već postoji u centru.");
        if (input.Active && (id == 0 || !await Db.CourtPhotos.AnyAsync(p => p.CourtId == id && p.IsPrimary, ct)))
            throw new BusinessException("Prvo sačuvajte neaktivan teren i dodajte glavnu sliku.");
    }

    protected override async Task<Court> CreateAsync(CourtRequest input, CancellationToken ct)
    {
        await ValidateAsync(input, 0, ct);
        return input.Adapt<Court>(Maps);
    }

    protected override async Task ApplyAsync(Court court, CourtRequest input, CancellationToken ct)
    {
        await ValidateAsync(input, court.Id, ct);
        if ((court.CenterId != input.CenterId || court.SportId != input.SportId) &&
            await Db.TimeSlots.AnyAsync(s => s.CourtId == court.Id, ct))
            throw new ConflictException("Teren s generisanim terminima ne može promijeniti centar ili sport.");
        if (court.Active && !input.Active) await RemoveAsync(court, ct);
        input.Adapt(court, Maps);
    }

    protected override async Task RemoveAsync(Court court, CancellationToken ct)
    {
        await Db.CheckClosureAsync(Set.Where(c => c.Id == court.Id), ct);
        court.Active = false;
    }

    public async Task DeleteUnusedAsync(int id, CancellationToken ct)
    {
        await using var tx = await Db.BeginCatalogAsync(ct);
        var court = await Set.SingleOrDefaultAsync(c => c.Id == id, ct) ?? throw new NotFoundException();
        if (court.Active) throw new ConflictException("Prvo deaktivirajte teren.");
        if (await Db.TimeSlots.AnyAsync(s => s.CourtId == id, ct) ||
            await Db.Rates.AnyAsync(r => r.CourtId == id, ct) ||
            await Db.OpeningHours.AnyAsync(h => h.CourtId == id, ct))
            throw new ConflictException("Teren ima termine, cijene ili radno vrijeme. Ostavite ga neaktivnim radi čuvanja historije.");
        if (await Db.CourtPhotos.AnyAsync(p => p.CourtId == id, ct) ||
            await Db.CourtAmenities.AnyAsync(a => a.CourtId == id, ct))
            throw new ConflictException("Prije brisanja uklonite slike i povezane sadržaje terena.");
        Set.Remove(court);
        await Db.SaveChangesAsync(ct);
        if (tx != null) await tx.CommitAsync(ct);
    }

    public async Task SetAmenitiesAsync(int id, AmenitiesRequest input, CancellationToken ct)
    {
        await Db.RequireCourtAsync(id, true, ct);
        var ids = input.AmenityIds.Distinct().ToArray();
        if (ids.Length != input.AmenityIds.Length ||
            (ids.Length > 0 && await Db.Amenities.CountAsync(a => ids.Contains(a.Id), ct) != ids.Length))
            throw new BusinessException("Odaberite postojeće sadržaje bez ponavljanja.");
        var old = await Db.CourtAmenities.Where(x => x.CourtId == id).ToListAsync(ct);
        Db.RemoveRange(old.Where(x => !ids.Contains(x.AmenityId)));
        foreach (int key in ids.Except(old.Select(x => x.AmenityId)))
            Db.Add(new CourtAmenity { CourtId = id, AmenityId = key });
        await Db.SaveChangesAsync(ct);
    }

    public async Task<PageResult<LookupDto>> AmenitiesAsync(int id, BaseSearchObject page, CancellationToken ct)
    {
        await Db.RequireCourtAsync(id, actor.IsAdmin, ct);
        return await (from link in Db.CourtAmenities join a in Db.Amenities on link.AmenityId equals a.Id
            where link.CourtId == id && (page.Query == null || a.Name.Contains(page.Query))
            orderby a.Name, a.Id select new LookupDto { Id = a.Id, Name = a.Name }).PageAsync(page, ct);
    }

    public async Task<RatingSummary> RatingSummaryAsync(int id, CancellationToken ct)
    {
        await Db.RequireCourtAsync(id, actor.IsAdmin, ct);
        var counts = await Ratings().Where(r => r.CourtId == id)
            .GroupBy(r => r.Value)
            .Select(g => new { Rating = g.Key, Count = g.Count() })
            .ToDictionaryAsync(x => x.Rating, x => x.Count, ct);

        var distribution = Enumerable.Range(1, 5)
            .Select(value => new RatingCount(value, counts.GetValueOrDefault(value))).ToArray();
        int total = distribution.Sum(x => x.Count);
        double? average = total == 0 ? null : distribution.Sum(x => (double)x.Rating * x.Count) / total;
        return new(total, average, distribution);
    }

    public async Task<PageResult<ReviewDto>> ReviewsAsync(int id, ReviewSearch page, CancellationToken ct)
    {
        await Db.RequireCourtAsync(id, actor.IsAdmin, ct);
        int userId = actor.Id;
        return await (from r in Db.Reviews join b in Db.Bookings on r.BookingId equals b.Id
            join s in Db.TimeSlots on b.TimeSlotId equals s.Id join u in Db.Users on b.UserId equals u.Id
            where s.CourtId == id && b.StatusId == BookingStates.Completed &&
                (!page.MineOnly || b.UserId == userId) &&
                (!page.Rating.HasValue || r.Rating == page.Rating) &&
                (page.Query == null || (r.Body != null && r.Body.Contains(page.Query)))
            orderby r.CreatedUtc descending, r.Id descending
            select new ReviewDto(r.Id, u.FirstName, r.Rating, r.Body, r.CreatedUtc, b.UserId == userId)).PageAsync(page, ct);
    }
}
