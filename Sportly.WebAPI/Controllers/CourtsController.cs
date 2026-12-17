using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Sportly.Model;
using Sportly.Services.Catalog;

namespace Sportly.WebAPI.Controllers;

public sealed class CourtsController(CourtService service)
    : BaseCRUDController<CourtDto,CourtSearch,CourtRequest,CourtRequest>(service)
{
    [HttpPost("search"), Authorize(Roles = Roles.Client)]
    public Task<PageResult<CourtDto>> Search(CourtSearch request, CancellationToken ct) =>
        service.SearchAsync(request, ct);

    [HttpGet("{id:int}/amenities")]
    public Task<PageResult<LookupDto>> Amenities(int id, [FromQuery] BaseSearchObject page, CancellationToken ct) =>
        service.AmenitiesAsync(id, page, ct);

    [HttpPut("{id:int}/amenities"), Authorize(Roles = Roles.Admin)]
    public async Task<IActionResult> SetAmenities(int id, AmenitiesRequest request, CancellationToken ct)
    {
        await service.SetAmenitiesAsync(id, request, ct);
        return NoContent();
    }

    [HttpGet("{id:int}/reviews")]
    public Task<PageResult<ReviewDto>> Reviews(int id, [FromQuery] ReviewSearch page, CancellationToken ct) =>
        service.ReviewsAsync(id, page, ct);

    [HttpGet("{id:int}/reviews/summary")]
    public Task<RatingSummary> RatingSummary(int id, CancellationToken ct) =>
        service.RatingSummaryAsync(id, ct);
}
