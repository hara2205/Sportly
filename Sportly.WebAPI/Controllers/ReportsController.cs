using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Sportly.Model;
using Sportly.Services;

namespace Sportly.WebAPI.Controllers;

[ApiController, Route("api/Reports"), Authorize(Roles = Roles.Admin)]
[ResponseCache(NoStore = true, Location = ResponseCacheLocation.None)]
public sealed class ReportsController(ReportService service) : ControllerBase
{
    [HttpGet("dashboard")]
    public Task<DashboardDto> Dashboard([FromQuery] ReportSearch search, CancellationToken ct) =>
        service.DashboardAsync(search, ct);

    [HttpGet("finance.pdf")]
    public async Task<IActionResult> Finance([FromQuery] ReportSearch search, CancellationToken ct) =>
        File(await service.FinanceAsync(search, ct), "application/pdf", $"Sportly-finansije-{search.From:yyyyMMdd}-{search.Through:yyyyMMdd}.pdf");

    [HttpGet("capacity.pdf")]
    public async Task<IActionResult> Capacity([FromQuery] ReportSearch search, CancellationToken ct) =>
        File(await service.CapacityAsync(search, ct), "application/pdf", $"Sportly-popunjenost-{search.From:yyyyMMdd}-{search.Through:yyyyMMdd}.pdf");
}
