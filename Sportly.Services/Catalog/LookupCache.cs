using Microsoft.Extensions.Caching.Memory;
using Sportly.Model;

namespace Sportly.Services.Catalog;

public sealed class LookupCache<T>(IMemoryCache memory) where T : class
{
    private long version;

    public async Task<PageResult<LookupDto>> ReadAsync(BaseSearchObject search,
        Func<Task<PageResult<LookupDto>>> load)
    {
        // Only cache bounded, shared dropdown pages. Never store arbitrary search strings.
        if (search.Page != 1 || !string.IsNullOrWhiteSpace(search.Query))
            return await load();

        var generation = Interlocked.Read(ref version);
        var key = (typeof(T), generation, search.PageSize, search.IncludeTotalCount);
        if (memory.TryGetValue(key, out PageResult<LookupDto>? result) && result != null) return result;
        result = await load();
        if (generation == Interlocked.Read(ref version))
            memory.Set(key, result, TimeSpan.FromMinutes(2));
        return result;
    }

    public void Invalidate() => Interlocked.Increment(ref version);
}
