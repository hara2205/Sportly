using Mapster;
using Microsoft.EntityFrameworkCore;
using Sportly.Model;
using Sportly.Services.Database;

namespace Sportly.Services;

public interface IBaseReadService<TDto, in TSearch>
{
    Task<PageResult<TDto>> GetAllAsync(TSearch search, CancellationToken ct);
    Task<TDto> GetByIdAsync(int id, CancellationToken ct);
}

public abstract class BaseReadService<TEntity,TDto,TSearch>(SportlyContext db, TypeAdapterConfig maps)
    : IBaseReadService<TDto,TSearch> where TEntity : class where TDto : class where TSearch : BaseSearchObject
{
    protected TypeAdapterConfig Maps => maps;
    protected SportlyContext Db => db;
    protected DbSet<TEntity> Set => db.Set<TEntity>();
    protected virtual IQueryable<TEntity> Visible => Set.AsNoTracking();
    protected abstract IQueryable<TEntity> Filter(IQueryable<TEntity> query, TSearch search);
    protected virtual IOrderedQueryable<TEntity> Sort(IQueryable<TEntity> query) =>
        query.OrderByDescending(x => EF.Property<int>(x, "Id"));

    protected virtual IQueryable<TDto> Project(IQueryable<TEntity> query) => query.ProjectToType<TDto>(Maps);

    public virtual async Task<PageResult<TDto>> GetAllAsync(TSearch search, CancellationToken ct)
    {
        var query = Filter(Visible, search);
        int? count = search.IncludeTotalCount ? await query.CountAsync(ct) : null;
        var items = await Project(Sort(query).Skip((search.Page - 1) * search.PageSize).Take(search.PageSize)).ToListAsync(ct);
        return new(items, search.Page, search.PageSize, count);
    }

    public async Task<TDto> GetByIdAsync(int id, CancellationToken ct) =>
        await Project(Visible.Where(x => EF.Property<int>(x, "Id") == id)).SingleOrDefaultAsync(ct) ?? throw new NotFoundException();
}
