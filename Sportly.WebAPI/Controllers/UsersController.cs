using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Sportly.Services.Catalog;
using Sportly.Model;
using Sportly.Services;

namespace Sportly.WebAPI.Controllers;

[Authorize(Roles = Roles.Admin)]
public sealed class UsersController(UserService service)
    : BaseCRUDController<UserDto,UserSearch,AdminCreateRequest,AdminUpdateRequest>(service)
{
    [HttpGet("{id:int:min(1)}/thumbnail")]
    [ResponseCache(NoStore = true, Location = ResponseCacheLocation.None)]
    public async Task<IActionResult> Thumbnail(int id, [FromServices] ProfilePhotoService photos, CancellationToken ct) =>
        File(await photos.ThumbnailAsync(id, ct), "image/jpeg");
}
