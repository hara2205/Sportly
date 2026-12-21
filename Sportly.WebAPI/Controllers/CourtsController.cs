using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Sportly.Model;
using Sportly.Services.Catalog;

namespace Sportly.WebAPI.Controllers;

public sealed class CourtsController(CourtService service)
    : BaseCRUDController<CourtDto,CourtSearch,CourtRequest,CourtRequest>(service)
{
    [HttpDelete("{id:int:min(1)}/permanent"), Authorize(Roles = Roles.Admin)]
    public async Task<IActionResult> DeleteUnused(int id, CancellationToken ct)
    {
        await service.DeleteUnusedAsync(id, ct);
        return NoContent();
    }

    [HttpPost("search"), Authorize(Roles = Roles.Client)]
    public Task<PageResult<CourtDto>> Search(CourtSearch request, CancellationToken ct) =>
        service.SearchAsync(request, ct);

    [HttpGet("{id:int}/amenities")]
    public Task<PageResult<LookupDto>> Amenities(int id, [FromQuery] BaseSearchObject search, CancellationToken ct) =>
        service.AmenitiesAsync(id, search, ct);

    [HttpPut("{id:int}/amenities"), Authorize(Roles = Roles.Admin)]
    public async Task<IActionResult> SetAmenities(int id, AmenitiesRequest request, CancellationToken ct)
    {
        await service.SetAmenitiesAsync(id, request, ct);
        return NoContent();
    }

    [HttpGet("{id:int}/reviews")]
    public Task<PageResult<ReviewDto>> Reviews(int id, [FromQuery] ReviewSearch search, CancellationToken ct) =>
        service.ReviewsAsync(id, search, ct);

    [HttpGet("{id:int}/reviews/summary")]
    public Task<RatingSummary> RatingSummary(int id, CancellationToken ct) =>
        service.RatingSummaryAsync(id, ct);
}
