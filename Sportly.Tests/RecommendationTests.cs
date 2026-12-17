using System.Net.Http.Json;
using Sportly.Model;
using Sportly.Services.Recommendations;
using Xunit;
using static System.Net.HttpStatusCode;

namespace Sportly.Tests;

public sealed partial class ApiTests
{
    private const string Feed = "/api/Recommendations";
    private const string Favorites = Feed + "/favorite-sports";

    [Fact]
    public async Task PersonalizationBelongsToLoggedInClient()
    {
        await VenueSeed();
        Assert.Equal(Unauthorized, (await client.GetAsync(Feed)).StatusCode);
        var response = await client.PostAsJsonAsync("/api/auth/register", new
        {
            username = "another", email = "another@example.invalid", firstName = "Ema",
            lastName = "Demo", password = "Demo2026!"
        });
        response.EnsureSuccessStatusCode();
        await Login("another");
        var cold = await client.GetFromJsonAsync<RecommendationPage>(Feed);
        Assert.False(cold!.HasProfile);
        Assert.Null(Assert.Single(cold.Items).Similarity);
        Assert.Equal(NoContent, (await client.PutAsJsonAsync(Favorites, new { sportIds = new[] { 1 } })).StatusCode);
        var item = Assert.Single((await client.GetFromJsonAsync<RecommendationPage>(Feed))!.Items);
        Assert.Equal(0.96, item.Similarity!.Value, 8);
        Assert.Equal(BadRequest, (await client.PutAsJsonAsync(Favorites, new { sportIds = new[] { 1, 1 } })).StatusCode);
        Assert.Single((await client.GetFromJsonAsync<PageResult<LookupDto>>(Favorites))!.Items);
        await Login();
        Assert.Empty((await client.GetFromJsonAsync<PageResult<LookupDto>>(Favorites))!.Items);
        await Login("desktop", "test");
        Assert.Equal(Forbidden, (await client.GetAsync(Feed)).StatusCode);
    }

    [Fact]
    public async Task SearchesAndBookingsContributeToCosine()
    {
        await VenueSeed();
        await Login();
        var result = await client.PostAsJsonAsync("/api/Courts/search",
            new { cityId = 1, sportId = 1, query = "Tenis", minRating = 4, maxPrice = 15 });
        result.EnsureSuccessStatusCode();
        var page = await client.GetFromJsonAsync<RecommendationPage>(Feed + "?includeTotalCount=true&pageSize=1");
        Assert.Equal(1, page!.TotalCount);
        var item = Assert.Single(page.Items);
        Assert.Equal(7, item.Reasons.Count);
        Assert.Equal(11.8 / 12, item.Similarity!.Value, 8);
        Assert.Equal(item.Similarity.Value, item.Reasons.Sum(r => r.Contribution), 8);
        Assert.Empty((await client.GetFromJsonAsync<RecommendationPage>(Feed + "?page=2&pageSize=1"))!.Items);
    }

    [Fact]
    public async Task BudgetAndBookingFrequencyAffectRank()
    {
        await VenueSeed();
        await Login();
        var court = Assert.Single((await client.GetFromJsonAsync<RecommendationPage>(Feed))!.Items).Court;
        var engine = new CosineRecommender(new Preferences(new HashSet<int>(), 15, 20, [],
            [new(1, 1, 15), new(1, 1, 15), new(2, 1, 15)]));
        var match = engine.Score(court);
        Assert.Equal((4 * 2 / Math.Sqrt(5) + 3 + 2 + 1 + 0.8) / 11, match.Similarity!.Value, 8);
        Assert.True(match.Similarity > engine.Score(court with { SportId = 2 }).Similarity);
        Assert.True(match.Similarity > engine.Score(court with { AverageRating = 3 }).Similarity);
        var missing = engine.Score(court with { PriceFrom = null, AverageRating = null });
        Assert.DoesNotContain(missing.Reasons, r => r.Feature is "budget" or "bookedPrice" or "rating");
        Assert.DoesNotContain(engine.Score(court with { PriceFrom = 25 }).Reasons,
            r => r.Feature is "budget" or "bookedPrice");
    }
}
