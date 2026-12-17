using Mapster;
using Microsoft.EntityFrameworkCore;
using Sportly.Model;
using Sportly.Services.Database;

namespace Sportly.Services;

public interface IBaseCRUDService<TDto,in TSearch,in TInsert,in TUpdate> : IBaseReadService<TDto,TSearch>
{
    Task<TDto> InsertAsync(TInsert request, CancellationToken ct);
    Task<TDto> UpdateAsync(int id, TUpdate request, CancellationToken ct);
    Task DeleteAsync(int id, CancellationToken ct);
}

public abstract class BaseCRUDService<TEntity,TDto,TSearch,TInsert,TUpdate>(SportlyContext db, TypeAdapterConfig maps)
    : BaseReadService<TEntity,TDto,TSearch>(db,maps), IBaseCRUDService<TDto,TSearch,TInsert,TUpdate>
    where TEntity : class where TDto : class where TSearch : BaseSearchObject
{
    protected virtual void AfterSave() { }

    protected abstract Task<TEntity> CreateAsync(TInsert request, CancellationToken ct);
    protected abstract Task ApplyAsync(TEntity entity, TUpdate request, CancellationToken ct);
    protected abstract Task RemoveAsync(TEntity entity, CancellationToken ct);

    private async Task<TEntity> FindAsync(int id, CancellationToken ct) =>
        await Visible.AsTracking().SingleOrDefaultAsync(x => EF.Property<int>(x, "Id") == id, ct)
        ?? throw new NotFoundException();

    public async Task<TDto> InsertAsync(TInsert request, CancellationToken ct)
    {
        var entity = await CreateAsync(request, ct);
        Set.Add(entity);
        await Db.SaveChangesAsync(ct);
        AfterSave();
        return await GetByIdAsync(Db.Entry(entity).Property<int>("Id").CurrentValue, ct);
    }
    public async Task<TDto> UpdateAsync(int id, TUpdate request, CancellationToken ct)
    {
        var entity = await FindAsync(id, ct);
        await ApplyAsync(entity, request, ct);
        await Db.SaveChangesAsync(ct);
        AfterSave();
        return await GetByIdAsync(Db.Entry(entity).Property<int>("Id").CurrentValue, ct);
    }
    public async Task DeleteAsync(int id, CancellationToken ct)
    {
        await RemoveAsync(await FindAsync(id, ct), ct);
        await Db.SaveChangesAsync(ct);
        AfterSave();
    }
}
