using System.Net.Http.Json;
using System.Net.Http.Headers;
using Microsoft.Extensions.Caching.Memory;
using Sportly.Model;
using Sportly.Services.Catalog;
using Sportly.Services.Database;
using Xunit;
using static System.Net.HttpStatusCode;

namespace Sportly.Tests;

public sealed partial class ApiTests
{
    [Fact]
    public async Task ProfilePhotoIsPrivateAndCanBeReplacedOrDeleted()
    {
        await VenueSeed();
        const string path = "/api/auth/me/photo";
        var png = Convert.FromBase64String("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=");
        async Task<HttpResponseMessage> Upload(byte[] content, string mime)
        {
            using var form = new MultipartFormDataContent();
            var image = new ByteArrayContent(content);
            image.Headers.ContentType = new MediaTypeHeaderValue(mime);
            form.Add(image, "file", "profile.png");
            return await client.PutAsync(path, form);
        }
        Assert.Equal(Unauthorized, (await client.GetAsync(path)).StatusCode);
        await Login();
        Assert.Equal(NotFound, (await client.GetAsync(path)).StatusCode);
        Assert.Equal(BadRequest, (await Upload(png, "image/jpeg")).StatusCode);
        Assert.Equal(NoContent, (await Upload(png, "image/png")).StatusCode);
        Assert.Equal(path, (await client.GetFromJsonAsync<ProfileDto>("/api/auth/me"))!.PhotoPath);
        var jpeg = await client.GetByteArrayAsync(path);
        Assert.True(jpeg.AsSpan().StartsWith(new byte[] { 255, 216 }));
        Assert.Equal(NoContent, (await Upload(jpeg, "image/jpeg")).StatusCode);
        Assert.Equal(BadRequest, (await Upload([1,2,3], "image/png")).StatusCode);
        await Login("desktop", "test");
        Assert.Null((await client.GetFromJsonAsync<UserDto>("/api/Users/2"))!.PhotoPath);
        Assert.True((await client.GetFromJsonAsync<UserDto>("/api/Users/2"))!.HasPhoto);
        Assert.NotEmpty(await client.GetByteArrayAsync("/api/Users/2/thumbnail"));
        Assert.Equal(NotFound, (await client.GetAsync(path)).StatusCode);
        Assert.Equal(NoContent, (await client.DeleteAsync(path)).StatusCode);
        await Login();
        Assert.Equal(Forbidden, (await client.GetAsync("/api/Users/2/thumbnail")).StatusCode);
        Assert.Equal(OK, (await client.GetAsync(path)).StatusCode);
        Assert.Equal(NoContent, (await client.DeleteAsync(path)).StatusCode);
        Assert.Null((await client.GetFromJsonAsync<ProfileDto>("/api/auth/me"))!.PhotoPath);
        Assert.Equal(NotFound, (await client.GetAsync(path)).StatusCode);
    }

    [Fact]
    public async Task LookupWritesInvalidateEveryCachedPageSize()
    {
        await VenueSeed();
        await Login("desktop", "test");
        const string path = "/api/Cities";
        async Task<PageResult<LookupDto>> Read(int size) =>
            (await client.GetFromJsonAsync<PageResult<LookupDto>>($"{path}?includeTotalCount=true&pageSize={size}"))!;
        Assert.Equal(1, (await Read(10)).TotalCount);
        Assert.Equal(1, (await Read(1)).TotalCount);
        var response = await client.PostAsJsonAsync(path, new { name = "Konjic" });
        var created = (await response.Content.ReadFromJsonAsync<LookupDto>())!;
        Assert.Equal(2, (await Read(1)).TotalCount);
        Assert.Contains((await Read(10)).Items, i => i.Name == "Konjic");
        var url = $"{path}/{created.Id}";
        (await client.PutAsJsonAsync(url, new { name = "Stolac" })).EnsureSuccessStatusCode();
        Assert.Contains((await Read(10)).Items, i => i.Name == "Stolac");
        (await client.DeleteAsync(url)).EnsureSuccessStatusCode();
        Assert.Equal(1, (await Read(10)).TotalCount);
    }

    [Fact]
    public async Task SharedLookupCacheSkipsFreeTextAndSeparatesCount()
    {
        using var memory = new MemoryCache(new MemoryCacheOptions());
        var cache = new LookupCache<City>(memory);
        int calls = 0;
        Task<PageResult<LookupDto>> Load() => Task.FromResult(new PageResult<LookupDto>([], 1, 10, ++calls));
        await cache.ReadAsync(new(), Load);
        await cache.ReadAsync(new(), Load);
        Assert.Equal(1, calls);
        await cache.ReadAsync(new() { IncludeTotalCount = true }, Load);
        await cache.ReadAsync(new() { Query = "Mostar" }, Load);
        await cache.ReadAsync(new() { Query = "Mostar" }, Load);
        Assert.Equal(4, calls);
    }
}
