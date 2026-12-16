using Microsoft.AspNetCore.Authorization;
using Sportly.Model;
using Sportly.Services;

namespace Sportly.WebAPI.Controllers;

[Authorize(Roles = Roles.Admin)]
public sealed class UsersController(UserService service)
    : BaseCRUDController<UserDto,UserSearch,AdminCreateRequest,AdminUpdateRequest>(service);
