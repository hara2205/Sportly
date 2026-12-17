using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Sportly.Services.Catalog;

namespace Sportly.WebAPI.Controllers;

[ApiController, Authorize, Route("api/auth/me/photo")]
[ResponseCache(NoStore = true, Location = ResponseCacheLocation.None)]
public sealed class ProfilePhotoController(ProfilePhotoService service) : ControllerBase
{
    [HttpGet]
    public async Task<IActionResult> Read(CancellationToken ct) =>
        File(await service.ReadAsync(ct), "image/jpeg");

    [HttpPut, RequestSizeLimit(GalleryService.MaxBytes + 65536)]
    public async Task<IActionResult> Upload(IFormFile file, CancellationToken ct)
    {
        await using var stream = file.OpenReadStream();
        await service.UploadAsync(stream, file.ContentType, ct);
        return NoContent();
    }

    [HttpDelete]
    public async Task<IActionResult> Delete(CancellationToken ct)
    {
        await service.DeleteAsync(ct);
        return NoContent();
    }
}
