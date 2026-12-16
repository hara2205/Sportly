using System.IdentityModel.Tokens.Jwt;
using System.Security.Claims;
using System.Text.Encodings.Web;
using Microsoft.AspNetCore.Authentication;
using Microsoft.AspNetCore.Authentication.JwtBearer;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Options;
using Microsoft.IdentityModel.Tokens;
using Sportly.Services;
using Sportly.Services.Database;

namespace Sportly.WebAPI.Security;

public sealed class CurrentUser(IHttpContextAccessor accessor) : ICurrentUser
{
    public bool IsAdmin => accessor.HttpContext?.User.IsInRole(Sportly.Model.Roles.Admin) == true;
    public int Id => int.TryParse(accessor.HttpContext?.User.FindFirstValue("sub"), out int id)
        ? id : throw new BusinessException("Prijava je obavezna.", 401);
}

public sealed class JwtIssuer(IConfiguration config) : ITokenIssuer
{
    private readonly SymmetricSecurityKey key = new(Convert.FromBase64String(config["Jwt:Key"]
        ?? throw new InvalidOperationException("Nedostaje Jwt__Key u .env.")));
    private readonly string issuer = config["Jwt:Issuer"] ?? throw new InvalidOperationException("Jwt__Issuer");
    private readonly string audience = config["Jwt:Audience"] ?? throw new InvalidOperationException("Jwt__Audience");

    public (string Token, DateTime ExpiresUtc) Issue(User account, string role)
    {
        var expiry = DateTime.UtcNow.AddMinutes(30);
        var jwt = new JwtSecurityToken(issuer, audience,
            [new Claim("sub", account.Id.ToString()), new Claim("role", role),
             new Claim("stamp", account.SecurityStamp.ToString()), new Claim("jti", Guid.NewGuid().ToString())],
            expires: expiry, signingCredentials: new SigningCredentials(key, SecurityAlgorithms.HmacSha256));
        return (new JwtSecurityTokenHandler().WriteToken(jwt), expiry);
    }

    public void Configure(JwtBearerOptions options)
    {
        if (key.KeySize < 256) throw new InvalidOperationException("JWT ključ je prekratak.");
        options.MapInboundClaims = false;
        options.IncludeErrorDetails = false;
        options.TokenValidationParameters = new()
        {
            ValidateIssuer = true, ValidIssuer = issuer, ValidateAudience = true, ValidAudience = audience,
            ValidateLifetime = true, ClockSkew = TimeSpan.Zero, ValidateIssuerSigningKey = true,
            IssuerSigningKey = key, ValidAlgorithms = [SecurityAlgorithms.HmacSha256], RoleClaimType = "role"
        };
        options.Events = new JwtBearerEvents
        {
            OnTokenValidated = async context =>
            {
                var claims = context.Principal!;
                if (!int.TryParse(claims.FindFirstValue("sub"), out int id) ||
                    !Guid.TryParse(claims.FindFirstValue("stamp"), out Guid stamp))
                {
                    context.Fail("Nevažeća prijava.");
                    return;
                }
                var db = context.HttpContext.RequestServices.GetRequiredService<SportlyContext>();
                var role = claims.FindFirstValue("role");
                if (!await db.Users.AnyAsync(u => u.Id == id && u.Active && u.SecurityStamp == stamp &&
                    db.Roles.Any(r => r.Id == u.RoleId && r.Name == role), context.HttpContext.RequestAborted))
                    context.Fail("Prijava više ne vrijedi.");
            }
        };
    }
}

public sealed class RecoveryHandler(IOptionsMonitor<AuthenticationSchemeOptions> options, ILoggerFactory logger,
    UrlEncoder encoder, AccountService accounts) : AuthenticationHandler<AuthenticationSchemeOptions>(options, logger, encoder)
{
    public const string SchemeName = "Recovery";
    public const string Header = "X-Recovery-Code";
    protected override async Task<AuthenticateResult> HandleAuthenticateAsync()
    {
        var code = Request.Headers[Header].ToString();
        if (code.Length != 48) return AuthenticateResult.NoResult();
        int? id = await accounts.VerifyRecoveryAsync(code, Context.RequestAborted);
        if (id == null) return AuthenticateResult.Fail("Nevažeći kod.");
        var identity = new ClaimsIdentity([new Claim("sub", id.Value.ToString())], SchemeName);
        return AuthenticateResult.Success(new AuthenticationTicket(new ClaimsPrincipal(identity), SchemeName));
    }
}
