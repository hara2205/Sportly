using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Sportly.Model;
using Sportly.Services.Catalog;

namespace Sportly.WebAPI.Controllers;

[ApiController, Authorize, Route("api/Courts/{courtId:int}")]
public sealed class ScheduleController(ScheduleService service) : ControllerBase
{
    [HttpGet("hours")]
    public Task<PageResult<HoursDto>> Hours(int courtId, [FromQuery] ScheduleSearch search, CancellationToken ct) =>
        service.HoursAsync(courtId, search, ct);

    [HttpGet("rates")]
    public Task<PageResult<RateDto>> Prices(int courtId, [FromQuery] ScheduleSearch search, CancellationToken ct) =>
        service.PricesAsync(courtId, search, ct);

    [HttpPut("schedule/{isoDay:int:range(1,7)}"), Authorize(Roles = Roles.Admin)]
    public Task<PlanResult> SetDay(int courtId, int isoDay, DayPlan input, CancellationToken ct) =>
        service.SetDayAsync(courtId, isoDay, input, ct);

    [HttpPost("slots/generate"), Authorize(Roles = Roles.Admin)]
    public Task<GenerationResult> Generate(int courtId, GenerateSlots range, CancellationToken ct) =>
        service.GenerateAsync(courtId, range, ct);

    [HttpPut("slots/{id:int}"), Authorize(Roles = Roles.Admin)]
    public async Task<IActionResult> SetEnabled(int courtId, int id, SlotChange request, CancellationToken ct)
    {
        await service.SetEnabledAsync(courtId, id, request.Enabled, ct);
        return NoContent();
    }

    [HttpGet("slots")]
    public Task<PageResult<TimeSlotDto>> Calendar(int courtId, [FromQuery] CalendarSearch search, CancellationToken ct) =>
        service.CalendarAsync(courtId, search, ct);
}
