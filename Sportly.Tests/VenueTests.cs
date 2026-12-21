using System.Net.Http.Json;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.EntityFrameworkCore;
using Sportly.Model;
using Sportly.Services.Database;
using Xunit;
using static System.Net.HttpStatusCode;

namespace Sportly.Tests;

public sealed partial class ApiTests
{
    private async Task VenueSeed()
    {
        await Seed();
        await Register();
        using var scope = app.Services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<SportlyContext>();
        db.AddRange(new City { Id = 1, Name = "Mostar" }, new Sport { Id = 1, Name = "Tenis" },
            new Amenity { Id = 1, Name = "Parking" },
            new Center { Id = 1, CityId = 1, Name = "Arena", Address = "Sportska 1", Active = true },
            new Court { Id = 1, Name = "Tenis A", Description = "Šljaka", CenterId = 1, SportId = 1, Active = true },
            new CourtPhoto { Id = 1, CourtId = 1, Path = "/demo/court-1-0.svg", ThumbnailPath = "/demo/court-1-0.svg", IsPrimary = true },
            new Rate { Id = 1, CourtId = 1, IsoDay = 1, StartMinute = 600, EndMinute = 720, ValidFrom = new(2020,1,1), HourlyPrice = 15 },
            new TimeSlot { Id = 1, CourtId = 1, RateId = 1, StartUtc = new DateTime(2025,1,6,9,0,0,DateTimeKind.Utc), Enabled = true },
            new Booking { Id = 1, UserId = 2, TimeSlotId = 1, StatusId = BookingStates.Completed, QuotedAmount = 15, MethodId = 2 },
            new Review { BookingId = 1, Rating = 4, Body = "Odlično" });
        await db.SaveChangesAsync();
    }

    [Fact]
    public async Task CourtFiltersAndHistory()
    {
        await VenueSeed();
        await Login();
        var result = await client.PostAsJsonAsync("/api/Courts/search",
            new { cityId = 1, sportId = 1, query = "Tenis", minRating = 4, maxPrice = 15 });
        Assert.Equal(OK, result.StatusCode);
        var item = Assert.Single((await result.Content.ReadFromJsonAsync<PageResult<CourtDto>>())!.Items);
        Assert.Equal(4d, item.AverageRating);
        Assert.Equal(15m, item.PriceFrom);
        Assert.Equal(1, item.PrimaryPhotoId);
        foreach (string q in new[] { "maxPrice=14", "minRating=4.1", "cityId=2", "sportId=2", "query=xyz" })
            Assert.Empty((await client.GetFromJsonAsync<PageResult<CourtDto>>("/api/Courts?"+q))!.Items);
        Assert.Single((await client.GetFromJsonAsync<PageResult<ReviewDto>>("/api/Courts/1/reviews"))!.Items);
        using var scope = app.Services.CreateScope();
        Assert.Equal(2, (await scope.ServiceProvider.GetRequiredService<SportlyContext>().SearchEntries.SingleAsync()).UserId);
    }

    [Fact]
    public async Task OnlyAdminCanRemoveAnUnusedInactiveCourt()
    {
        await VenueSeed();
        await Login();
        Assert.Equal(Forbidden, (await client.DeleteAsync("/api/Courts/1/permanent")).StatusCode);
        await Login("desktop","test");
        Assert.Equal(Conflict, (await client.DeleteAsync("/api/Courts/1/permanent")).StatusCode);
        Assert.Equal(NoContent, (await client.DeleteAsync("/api/Courts/1")).StatusCode);
        Assert.Equal(Conflict, (await client.DeleteAsync("/api/Courts/1/permanent")).StatusCode);
        var draft = new { name = "Prazan", sportId = 1, centerId = 1, description = "Parket", active = false };
        using var result = await client.PostAsJsonAsync("/api/Courts",draft);
        var path = "/api/Courts/" + (await result.Content.ReadFromJsonAsync<CourtDto>())!.Id;
        Assert.Equal(NoContent, (await client.DeleteAsync(path + "/permanent")).StatusCode);
        Assert.Equal(NotFound, (await client.GetAsync(path)).StatusCode);
    }

    [Fact]
    public async Task VenueAdministration()
    {
        await VenueSeed();
        await Login("desktop","test");
        var center = await client.PostAsJsonAsync("/api/Centers", new { name = "Drugi", cityId = 1, address = "Trg 1", active = true });
        Assert.Equal(Created, center.StatusCode);
        var draft = new { name = "Teren B", sportId = 1, centerId = 1, description = "Parket", active = false };
        var created = await client.PostAsJsonAsync("/api/Courts", draft);
        Assert.Equal(Created, created.StatusCode);
        var court = (await created.Content.ReadFromJsonAsync<CourtDto>())!;
        Assert.Null(court.AverageRating);
        var path = "/api/Courts/" + court.Id;
        Assert.Equal(BadRequest, (await client.PutAsJsonAsync(path, draft with { active = true })).StatusCode);
        Assert.Equal(NoContent, (await client.PutAsJsonAsync(path+"/amenities",new { amenityIds = new[] {1} })).StatusCode);
        Assert.Single((await client.GetFromJsonAsync<PageResult<LookupDto>>(path+"/amenities"))!.Items);
        Assert.Equal(NoContent, (await client.DeleteAsync("/api/Centers/1")).StatusCode);
        await Login();
        Assert.Equal(NotFound, (await client.GetAsync(path)).StatusCode);
        Assert.Equal(NotFound, (await client.GetAsync("/api/Courts/1")).StatusCode);
        Assert.Equal(Forbidden, (await client.DeleteAsync("/api/Courts/1")).StatusCode);
    }
}
