using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Sportly.Model;
using Sportly.Services.Recommendations;

namespace Sportly.WebAPI.Controllers;

[ApiController, Authorize(Roles = Roles.Client), Route("api/Recommendations")]
public sealed class RecommendationsController(RecommendationService service) : ControllerBase
{
    [HttpGet]
    public Task<RecommendationPage> Get([FromQuery] CourtSearch search,CancellationToken ct) =>
        service.GetAsync(search,ct);

    [HttpGet("favorite-sports")]
    public Task<PageResult<LookupDto>> Favorites([FromQuery] BaseSearchObject search,CancellationToken ct) =>
        service.FavoritesAsync(search,ct);

    [HttpPut("favorite-sports")]
    public async Task<IActionResult> Save(FavoriteSportsRequest request,CancellationToken ct)
    {
        await service.SaveFavoritesAsync(request,ct);
        return NoContent();
    }
}
