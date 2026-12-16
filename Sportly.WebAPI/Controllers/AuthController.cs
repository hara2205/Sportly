using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.RateLimiting;
using Sportly.Model;
using Sportly.Services;
using Sportly.WebAPI.Security;

namespace Sportly.WebAPI.Controllers;

[ApiController, Route("api/auth"), Authorize]
public sealed class AuthController(AccountService service) : ControllerBase
{
    [HttpPost("register"), AllowAnonymous, EnableRateLimiting("login")]
    public async Task<ActionResult<ProfileDto>> Register(RegisterRequest request, CancellationToken ct) =>
        StatusCode(201, await service.RegisterAsync(request, ct));

    [HttpPost("login"), AllowAnonymous, EnableRateLimiting("login")]
    public Task<LoginResponse> Login(LoginRequest request, CancellationToken ct) => service.LoginAsync(request, ct);

    [HttpPost("login/email"), AllowAnonymous, EnableRateLimiting("recovery")]
    public async Task<IActionResult> EmailLogin(RecoveryRequest request, CancellationToken ct)
    {
        await service.RequestRecoveryAsync(request, ct);
        return Accepted();
    }

    [HttpPost("reset-password"), Authorize(AuthenticationSchemes = RecoveryHandler.SchemeName)]
    [EnableRateLimiting("login")]
    public async Task<IActionResult> ResetPassword(NewPasswordRequest request, CancellationToken ct)
    {
        await service.ResetPasswordAsync(request, Request.Headers[RecoveryHandler.Header].ToString(), ct);
        return NoContent();
    }

    [HttpPost("logout")]
    public async Task<IActionResult> Logout(CancellationToken ct)
    {
        await service.LogoutAsync(ct);
        return NoContent();
    }

    [HttpGet("me")]
    public Task<ProfileDto> Profile(CancellationToken ct) => service.ProfileAsync(ct);

    [HttpPut("me")]
    public Task<ProfileDto> Edit(ProfileRequest request, CancellationToken ct) => service.EditAsync(request, ct);

    [HttpPut("password")]
    public async Task<IActionResult> ChangePassword(ChangePasswordRequest request, CancellationToken ct)
    {
        await service.ChangePasswordAsync(request, ct);
        return NoContent();
    }
}
