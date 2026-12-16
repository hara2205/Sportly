using Mapster;
using Microsoft.EntityFrameworkCore;
using Sportly.Model;
using Sportly.Services.Database;

namespace Sportly.Services.Catalog;

public sealed class CenterService(SportlyContext db, TypeAdapterConfig maps, ICurrentUser actor)
    : BaseCRUDService<Center,CenterDto,CenterSearch,CenterRequest,CenterRequest>(db,maps)
{
    protected override IQueryable<Center> Visible => actor.IsAdmin ? base.Visible : base.Visible.Where(c => c.Active);

    protected override IQueryable<CenterDto> Project(IQueryable<Center> query) =>
        from c in query join city in Db.Cities on c.CityId equals city.Id
        orderby c.Id descending
        select new CenterDto(c.Id, city.Id, city.Name, c.Name, c.Address, c.Active);

    protected override IQueryable<Center> Filter(IQueryable<Center> query, CenterSearch search)
    {
        if (search.CityId.HasValue) query = query.Where(c => c.CityId == search.CityId);
        if (search.Active.HasValue) query = query.Where(c => c.Active == search.Active);
        if (!string.IsNullOrWhiteSpace(search.Query)) query = query.Where(c => c.Name.Contains(search.Query.Trim()));
        return query;
    }

    private async Task ValidateAsync(CenterRequest request, int id, CancellationToken ct)
    {
        request.Name = request.Name.Trim();
        request.Address = request.Address.Trim();
        if (request.Name.Length < 2 || request.Address.Length < 3)
            throw new BusinessException("Unesite naziv od najmanje 2 i adresu od najmanje 3 znaka.");
        if (!await Db.Cities.AnyAsync(c => c.Id == request.CityId, ct))
            throw new BusinessException("Grad ne postoji.");
        if (await Set.AnyAsync(c => c.CityId == request.CityId && c.Name == request.Name && c.Id != id, ct))
            throw new ConflictException("U gradu već postoji centar s tim nazivom.");
    }

    protected override async Task<Center> CreateAsync(CenterRequest input, CancellationToken ct)
    {
        await ValidateAsync(input, 0, ct);
        return input.Adapt<Center>(Maps);
    }

    protected override async Task ApplyAsync(Center center, CenterRequest input, CancellationToken ct)
    {
        await ValidateAsync(input, center.Id, ct);
        if (center.Active && !input.Active) await RemoveAsync(center, ct);
        input.Adapt(center, Maps);
    }

    protected override async Task RemoveAsync(Center center, CancellationToken ct)
    {
        await Db.CheckClosureAsync(Db.Courts.Where(c => c.CenterId == center.Id), ct);
        center.Active = false;
    }
}
