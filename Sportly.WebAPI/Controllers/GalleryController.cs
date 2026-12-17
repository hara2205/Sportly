using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Sportly.Model;
using Sportly.Services.Catalog;

namespace Sportly.WebAPI.Controllers;

[ApiController, Authorize, Route("api/Courts/{courtId:int}/photos")]
public sealed class GalleryController(GalleryService service) : ControllerBase
{
    [HttpGet]
    public Task<PageResult<PhotoDto>> List(int courtId, [FromQuery] BaseSearchObject search, CancellationToken ct) =>
        service.ListAsync(courtId, search, ct);

    [HttpGet("{id:int}")]
    public async Task<IActionResult> Read(int courtId, int id, [FromQuery] bool thumbnail, CancellationToken ct)
    {
        var photo = await service.ReadAsync(courtId, id, thumbnail, ct);
        return File(photo.Bytes, photo.ContentType);
    }

    [HttpPost, Authorize(Roles = Roles.Admin), RequestSizeLimit(GalleryService.MaxBytes + 65536)]
    public async Task<ActionResult<PhotoDto>> Upload(int courtId, IFormFile file, CancellationToken ct)
    {
        await using var stream = file.OpenReadStream();
        return StatusCode(201, await service.UploadAsync(courtId, stream, file.ContentType, ct));
    }

    [HttpPut("{id:int}/primary"), Authorize(Roles = Roles.Admin)]
    public async Task<IActionResult> Primary(int courtId, int id, CancellationToken ct)
    {
        await service.SetPrimaryAsync(courtId, id, ct);
        return NoContent();
    }

    [HttpDelete("{id:int}"), Authorize(Roles = Roles.Admin)]
    public async Task<IActionResult> Delete(int courtId, int id, CancellationToken ct)
    {
        await service.DeleteAsync(courtId, id, ct);
        return NoContent();
    }
}
