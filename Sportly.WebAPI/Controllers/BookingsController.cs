using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Sportly.Model;
using Sportly.Services;

namespace Sportly.WebAPI.Controllers;

[ApiController, Authorize(Roles = Roles.Admin + "," + Roles.Client), Route("api/Bookings")]
public sealed class BookingsController(BookingService service, BookingQueries queries) : ControllerBase
{
    [HttpGet]
    public Task<PageResult<BookingDto>> List([FromQuery] BookingSearch search, CancellationToken ct) =>
        queries.ListAsync(search, ct);

    [HttpGet("{id:int}")]
    public Task<BookingDto> Get(int id, CancellationToken ct) => queries.GetAsync(id, ct);

    [HttpGet("{id:int}/history")]
    public Task<PageResult<BookingEventDto>> History(int id, [FromQuery] BaseSearchObject search, CancellationToken ct) =>
        queries.HistoryAsync(id, search, ct);

    [HttpPost, Authorize(Roles = Roles.Client)]
    public async Task<ActionResult<BookingDto>> Create(BookingRequest request, CancellationToken ct)
    {
        var item = await service.CreateAsync(request, ct);
        return CreatedAtAction(nameof(Get), new { id = item.Id }, item);
    }

    [HttpPost("{id:int}/confirm"), Authorize(Roles = Roles.Admin)]
    public Task<BookingDto> Confirm(int id, CancellationToken ct) => service.ConfirmAsync(id, ct);

    [HttpPost("{id:int}/reject"), Authorize(Roles = Roles.Admin)]
    public Task<BookingDto> Reject(int id, ReasonRequest request, CancellationToken ct) => service.RejectAsync(id, request, ct);

    [HttpPost("{id:int}/cancel")]
    public Task<BookingDto> Cancel(int id, ReasonRequest request, CancellationToken ct) => service.CancelAsync(id, request, ct);

    [HttpPost("{id:int}/cash"), Authorize(Roles = Roles.Admin)]
    public Task<BookingDto> Cash(int id, CancellationToken ct) => service.CashAsync(id, ct);

    [HttpPost("{id:int}/complete"), Authorize(Roles = Roles.Admin)]
    public Task<BookingDto> Complete(int id, CancellationToken ct) => service.CompleteAsync(id, ct);

    [HttpPost("{id:int}/review"), Authorize(Roles = Roles.Client)]
    public Task<BookingDto> Review(int id, ReviewRequest request, CancellationToken ct) => service.ReviewAsync(id, request, ct);
}
