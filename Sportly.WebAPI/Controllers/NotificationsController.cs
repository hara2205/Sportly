using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Sportly.Model;
using Sportly.Services;

namespace Sportly.WebAPI.Controllers;

[ApiController, Authorize, Route("api/Notifications")]
public sealed class NotificationsController(NotificationService service) : ControllerBase
{
    [HttpGet]
    public Task<PageResult<NotificationDto>> List([FromQuery] NotificationSearch search,CancellationToken ct) =>
        service.ListAsync(search,ct);

    [HttpGet("unread-count")]
    public Task<int> Count(CancellationToken ct) => service.CountAsync(ct);

    [HttpPut("{id:int}/read")]
    public async Task<IActionResult> Read(int id,CancellationToken ct)
    {
        await service.ReadAsync(id,ct);
        return NoContent();
    }
}
