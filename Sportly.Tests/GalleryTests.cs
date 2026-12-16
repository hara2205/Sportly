using System.Net.Http.Json;
using System.Net.Http.Headers;
using Sportly.Model;
using Xunit;
using static System.Net.HttpStatusCode;

namespace Sportly.Tests;

public sealed partial class ApiTests
{
    [Fact]
    public async Task GalleryRequiresOwnershipAndValidImage()
    {
        await VenueSeed();
        await Login("desktop", "test");
        const string path = "/api/Courts/1/photos";
        async Task<HttpResponseMessage> Send(byte[] bytes)
        {
            using var form = new MultipartFormDataContent();
            var image = new ByteArrayContent(bytes);
            image.Headers.ContentType = new MediaTypeHeaderValue("image/png");
            form.Add(image, "file", "test.png");
            return await client.PostAsync(path, form);
        }
        Assert.Equal(BadRequest, (await Send([1,2,3,4])).StatusCode);
        var png = Convert.FromBase64String("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=");
        var result = await Send(png);
        Assert.Equal(Created, result.StatusCode);
        var item = (await result.Content.ReadFromJsonAsync<PhotoDto>())!;
        var url = path + "/" + item.Id;
        Assert.Equal(NoContent, (await client.PutAsync(url+"/primary",null)).StatusCode);
        Assert.Equal(Conflict, (await client.DeleteAsync(url)).StatusCode);
        await Login();
        Assert.Equal(Forbidden, (await Send(png)).StatusCode);
        Assert.Equal(NotFound, (await client.GetAsync("/api/Courts/2/photos/"+item.Id)).StatusCode);
        Assert.Equal("image/jpeg", (await client.GetAsync(url+"?thumbnail=true")).Content.Headers.ContentType!.MediaType);
        Assert.Equal(NotFound, (await client.GetAsync("/demo/court-1-0.svg")).StatusCode);
        await Login("desktop","test");
        Assert.Equal(NoContent, (await client.PutAsync(path+"/1/primary",null)).StatusCode);
        Assert.Equal(NoContent, (await client.DeleteAsync(url)).StatusCode);
    }
}
