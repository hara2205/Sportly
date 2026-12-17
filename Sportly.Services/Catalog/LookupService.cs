using Mapster;
using Microsoft.EntityFrameworkCore;
using Sportly.Model;
using Sportly.Services.Database;

namespace Sportly.Services.Catalog;

public sealed class LookupService<T>(SportlyContext db, TypeAdapterConfig maps, LookupCache<T> cache)
    : BaseCRUDService<T,LookupDto,BaseSearchObject,LookupRequest,LookupRequest>(db,maps) where T : class
{
    public override Task<PageResult<LookupDto>> GetAllAsync(BaseSearchObject search, CancellationToken ct) =>
        cache.ReadAsync(search, () => base.GetAllAsync(search, ct));

    protected override void AfterSave() => cache.Invalidate();

    private bool Coded => Db.Model.FindEntityType(typeof(T))!.FindProperty("Code") != null;
    private bool Fixed(T entity)
    {
        var entry = Db.Entry(entity);
        if (entity is Role role) return role.Name is Roles.Admin or Roles.Client;
        if (!Coded) return false;
        int last = typeof(T) == typeof(PaymentMethod) ? 2 : typeof(T) == typeof(RefundStatus) ? 3 : 4;
        return entry.Property<int>("Id").CurrentValue <= last;
    }

    protected override IQueryable<T> Filter(IQueryable<T> query, BaseSearchObject search)
    {
        var term = search.Query?.Trim();
        return string.IsNullOrEmpty(term) ? query : query.Where(x => EF.Property<string>(x, "Name").Contains(term));
    }

    private async Task ValidateAsync(LookupRequest input, int id, CancellationToken ct)
    {
        input.Name = input.Name.Trim();
        int max = Db.Model.FindEntityType(typeof(T))!.FindProperty("Name")!.GetMaxLength()!.Value;
        if (input.Name.Length < 2 || input.Name.Length > max)
            throw new BusinessException($"Naziv mora imati između 2 i {max} znakova.");
        if (!Coded && input.Code != null) throw new BusinessException("Ovaj šifarnik nema kod.");
        if (await Set.AnyAsync(x => EF.Property<int>(x,"Id") != id && EF.Property<string>(x,"Name") == input.Name, ct))
            throw new ConflictException("Naziv već postoji.");
    }

    protected override async Task<T> CreateAsync(LookupRequest input, CancellationToken ct)
    {
        await ValidateAsync(input, 0, ct);
        if (Coded && string.IsNullOrWhiteSpace(input.Code)) throw new BusinessException("Kod je obavezan.");
        var entity = input.Adapt<T>(Maps);
        if (Coded)
        {
            int max = await Set.MaxAsync(x => (int?)EF.Property<int>(x,"Id"), ct) ?? 0;
            Db.Entry(entity).Property<int>("Id").CurrentValue = max + 1;
        }
        return entity;
    }

    protected override async Task ApplyAsync(T entity, LookupRequest input, CancellationToken ct)
    {
        var entry = Db.Entry(entity);
        await ValidateAsync(input, entry.Property<int>("Id").CurrentValue, ct);
        if (entity is Role && Fixed(entity)) throw new ConflictException("Sistemska uloga je zaštićena.");
        if (Coded && input.Code != null && entry.Property<string>("Code").CurrentValue != input.Code)
            throw new ConflictException("Kod je nepromjenjiv.");
        entry.Property<string>("Name").CurrentValue = input.Name;
    }

    protected override Task RemoveAsync(T entity, CancellationToken ct)
    {
        if (Fixed(entity)) throw new ConflictException("Sistemski zapis se ne može obrisati.");
        Set.Remove(entity);
        return Task.CompletedTask;
    }
}
