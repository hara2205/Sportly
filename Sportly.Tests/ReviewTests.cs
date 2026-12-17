using System.Net.Http.Json;
using Microsoft.Extensions.DependencyInjection;
using Sportly.Model;
using Sportly.Services.Database;
using Xunit;
using static System.Net.HttpStatusCode;

namespace Sportly.Tests;

public sealed partial class ApiTests
{
    private const string CourtReviews = "/api/Courts/1/reviews";

    [Fact]
    public async Task ReviewFiltersRespectCurrentAccount()
    {
        await VenueSeed();
        Assert.Equal(Unauthorized, (await client.GetAsync(CourtReviews + "/summary")).StatusCode);
        await Login();
        var page = await client.GetFromJsonAsync<PageResult<ReviewDto>>(
            CourtReviews + "?mineOnly=true&rating=4&includeTotalCount=true");
        Assert.Equal(1, page!.TotalCount);
        Assert.True(Assert.Single(page.Items).IsMine);
        Assert.Empty((await client.GetFromJsonAsync<PageResult<ReviewDto>>(CourtReviews + "?rating=5"))!.Items);
        Assert.Equal(BadRequest, (await client.GetAsync(CourtReviews + "?rating=6")).StatusCode);
        await Login("desktop", "test");
        Assert.False(Assert.Single((await client.GetFromJsonAsync<PageResult<ReviewDto>>(CourtReviews))!.Items).IsMine);
        Assert.Empty((await client.GetFromJsonAsync<PageResult<ReviewDto>>(CourtReviews + "?mineOnly=true"))!.Items);
        Assert.Equal(Forbidden, (await client.PostAsJsonAsync("/api/Bookings/1/review", new { rating = 5 })).StatusCode);
    }

    [Fact]
    public async Task NoRatingsUntilBookingIsCompleted()
    {
        await VenueSeed();
        await Login();
        using var scope = app.Services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<SportlyContext>();
        var booking = await db.Bookings.FindAsync(1);
        booking!.StatusId = BookingStates.Confirmed;
        await db.SaveChangesAsync();
        var summary = await client.GetFromJsonAsync<RatingSummary>(CourtReviews + "/summary");
        Assert.Null(summary!.AverageRating);
        Assert.Equal(0, summary.TotalCount);
        Assert.Equal(5, summary.Distribution.Count);
        Assert.All(summary.Distribution, x => Assert.Equal(0, x.Count));
        Assert.Empty((await client.GetFromJsonAsync<PageResult<ReviewDto>>(CourtReviews))!.Items);
    }

    [Fact]
    public async Task ReviewValidationAndBookingOwnership()
    {
        await VenueSeed();
        await Login();
        const string path = "/api/Bookings/1/review";
        foreach (int rating in new[] { 0, 6 })
            Assert.Equal(BadRequest, (await client.PostAsJsonAsync(path, new { rating })).StatusCode);
        Assert.Equal(BadRequest, (await client.PostAsJsonAsync(path, new { rating = 1, body = new string('a', 1501) })).StatusCode);
        var registration = await client.PostAsJsonAsync("/api/auth/register", new
        {
            username = "another", email = "another@example.invalid", firstName = "Ema",
            lastName = "Demo", password = "Demo2026!"
        });
        registration.EnsureSuccessStatusCode();
        await Login("another");
        Assert.Equal(NotFound, (await client.PostAsJsonAsync(path, new { rating = 1 })).StatusCode);
    }
}
