using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Security.Cryptography;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.DataProtection;
using Microsoft.AspNetCore.Mvc.Testing;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.DependencyInjection.Extensions;
using Sportly.Model;
using Sportly.Services;
using Sportly.Services.Database;
using Sportly.Services.Payments;
using Xunit;
using static System.Net.HttpStatusCode;

namespace Sportly.Tests;

public sealed partial class ApiTests : IDisposable
{
    private sealed class TestMail : IRecoveryMail
    {
        public bool Ready => true;
        public string Code { get; private set; } = "";
        public Task SendAsync(string address, string code, CancellationToken ct)
        {
            Code = code;
            return Task.CompletedTask;
        }
    }

    private readonly TestMail mail = new();
    private readonly WebApplicationFactory<Program> app;
    private readonly HttpClient client;
    public ApiTests()
    {
        string name = Guid.NewGuid().ToString();
        app = new WebApplicationFactory<Program>().WithWebHostBuilder(web =>
        {
            web.UseSetting("Jwt:Key", Convert.ToBase64String(RandomNumberGenerator.GetBytes(48)));
            web.UseSetting("Jwt:Issuer", "Tests");
            web.UseSetting("Jwt:Audience", "Tests");
            web.UseSetting("ConnectionStrings:Sportly", "Server=unused;Database=tests");
            web.ConfigureServices(services =>
            {
                services.AddDataProtection().PersistKeysToFileSystem(new DirectoryInfo(Path.Combine(AppContext.BaseDirectory, "TestKeys")));
                services.RemoveAll<DbContextOptions<SportlyContext>>();
                services.AddDbContext<SportlyContext>(o => o.UseInMemoryDatabase(name));
                services.AddSingleton<IRecoveryMail>(mail);
                services.AddSingleton(new SandboxOptions());
                services.AddScoped(_ => new SandboxGateway(new HttpClient(paypal, false),
                    paypal.Enabled ? new SandboxOptions { ClientId = "test", Secret = "test",
                        ReturnUrl = "https://example.invalid/approved", CancelUrl = "https://example.invalid/cancel" }
                    : new SandboxOptions()));
                services.AddSingleton<TimeProvider>(new ScheduleClock());
            });
        });
        client = app.CreateClient();
    }

    public void Dispose() { client.Dispose(); app.Dispose(); }

    private async Task Seed()
    {
        using var scope = app.Services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<SportlyContext>();
        Assert.True(db.Database.IsInMemory());
        await db.Database.EnsureCreatedAsync();
        db.AddRange(new Role { Id = 1, Name = Roles.Admin }, new Role { Id = 2, Name = Roles.Client });
        db.Add(new User { FirstName = "Test", LastName = "Admin", Username = "desktop",
            RoleId = 1, Active = true, Email = "admin@example.invalid", PasswordHash = BCrypt.Net.BCrypt.HashPassword("test", 4) });
        await db.SaveChangesAsync();
    }

    private async Task Register()
    {
        var response = await client.PostAsJsonAsync("/api/auth/register", new
        {
            username = "client", email = "client@example.invalid", firstName = "Ema", lastName = "Demo", password = "Demo2026!"
        });
        Assert.Equal(Created, response.StatusCode);
        Assert.DoesNotContain("password", await response.Content.ReadAsStringAsync(), StringComparison.OrdinalIgnoreCase);
    }

    private async Task<string> Login(string username = "client", string password = "Demo2026!")
    {
        var response = await client.PostAsJsonAsync("/api/auth/login", new { username, password });
        Assert.Equal(OK, response.StatusCode);
        var result = await response.Content.ReadFromJsonAsync<LoginResponse>();
        client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", result!.Token);
        return result.Token;
    }

    [Fact]
    public async Task SwaggerAndAnonymousAccess()
    {
        var json = await client.GetStringAsync("/swagger/v1/swagger.json");
        Assert.Contains("/api/auth/login", json);
        Assert.Contains("/api/Cities", json);
        Assert.Equal(Unauthorized, (await client.GetAsync("/api/Cities")).StatusCode);
        Assert.Equal(Unauthorized, (await client.GetAsync("/api/auth/me")).StatusCode);
        Assert.Equal(Unauthorized, (await client.GetAsync("/health")).StatusCode);
        Assert.Equal(BadRequest, (await client.PostAsJsonAsync("/api/auth/register", new
        {
            username = "client", email = "client@example.invalid", firstName = "Ema", lastName = "Demo",
            password = "Demo2026!", role = "Admin"
        })).StatusCode);
    }

    [Fact]
    public async Task ClientAccessAndLogout()
    {
        await Seed();
        await Register();
        await Login();
        Assert.Equal(OK, (await client.GetAsync("/api/auth/me")).StatusCode);
        Assert.Equal(Forbidden, (await client.GetAsync("/api/Roles")).StatusCode);
        Assert.Equal(Forbidden, (await client.PostAsJsonAsync("/api/Cities", new { name = "Grad" })).StatusCode);
        Assert.Equal(BadRequest, (await client.GetAsync("/api/Cities?pageSize=101")).StatusCode);
        Assert.Equal(NoContent, (await client.PostAsync("/api/auth/logout", null)).StatusCode);
        Assert.Equal(Unauthorized, (await client.GetAsync("/api/auth/me")).StatusCode);
        var valid = await Login();
        client.DefaultRequestHeaders.Authorization = new("Bearer", valid[..^8] + "12345678");
        Assert.Equal(Unauthorized, (await client.GetAsync("/api/auth/me")).StatusCode);
    }

    [Fact]
    public async Task AdminCrudAndSystemProtection()
    {
        await Seed();
        await Login("desktop", "test");
        foreach (var path in new[] { "Cities", "Sports", "Amenities", "Roles", "BookingStatuses",
                     "PaymentStatuses", "RefundStatuses", "PaymentMethods" })
        {
            var url = "/api/" + path;
            var request = new LookupRequest { Name = "Novi naziv", Code = path.StartsWith("Booking") ||
                path.StartsWith("Payment") || path.StartsWith("Refund") ? "Custom" : null };
            var added = await client.PostAsJsonAsync(url, request);
            Assert.Equal(Created, added.StatusCode);
            Assert.Equal(Conflict, (await client.PostAsJsonAsync(url, request)).StatusCode);
            var item = await added.Content.ReadFromJsonAsync<LookupDto>();
            var page = await client.GetFromJsonAsync<PageResult<LookupDto>>(url+"?query=Novi&pageSize=1&includeTotalCount=true");
            Assert.Equal(1, page!.TotalCount);
            Assert.Equal(item!.Id, Assert.Single(page.Items).Id);
            var detail = url + "/" + item.Id;
            Assert.Equal(OK, (await client.PutAsJsonAsync(detail, new { name = "Drugi naziv" })).StatusCode);
            Assert.Equal("Drugi naziv", (await client.GetFromJsonAsync<LookupDto>(detail))!.Name);
            Assert.Equal(NoContent, (await client.DeleteAsync(detail)).StatusCode);
            Assert.Equal(NotFound, (await client.GetAsync(detail)).StatusCode);
        }
        Assert.Equal(Conflict, (await client.DeleteAsync("/api/BookingStatuses/1")).StatusCode);
        Assert.Equal(Conflict, (await client.DeleteAsync("/api/Roles/1")).StatusCode);
    }

    [Fact]
    public async Task RecoveryIsSingleUseAndRevokesSessions()
    {
        await Seed();
        await Register();
        var old = await Login();
        client.DefaultRequestHeaders.Authorization = null;
        var result = await client.PostAsJsonAsync("/api/auth/login/email", new { email = "client@example.invalid" });
        Assert.Equal(Accepted, result.StatusCode);
        Assert.Equal(48, mail.Code.Length);
        client.DefaultRequestHeaders.Add("X-Recovery-Code", mail.Code);
        Assert.Equal(Unauthorized, (await client.GetAsync("/api/auth/me")).StatusCode);
        var reset = new { newPassword = "Changed2026!", confirmPassword = "Changed2026!" };
        Assert.Equal(NoContent, (await client.PostAsJsonAsync("/api/auth/reset-password", reset)).StatusCode);
        Assert.Equal(Unauthorized, (await client.PostAsJsonAsync("/api/auth/reset-password", reset)).StatusCode);
        client.DefaultRequestHeaders.Authorization = new("Bearer", old);
        Assert.Equal(Unauthorized, (await client.GetAsync("/api/auth/me")).StatusCode);
        await Login(password: reset.newPassword);
    }

    [Fact]
    public async Task ProfileAndPasswordUseAuthenticatedIdentity()
    {
        await Seed();
        await Register();
        await Login();
        Assert.Equal(Forbidden, (await client.GetAsync("/api/Users")).StatusCode);
        var edit = await client.PutAsJsonAsync("/api/auth/me", new
            { firstName = "Sara", lastName = "Demo", minPrice = 10, maxPrice = 30, userId = 1 });
        Assert.Equal(OK, edit.StatusCode);
        var profile = await edit.Content.ReadFromJsonAsync<ProfileDto>();
        Assert.Equal("client", profile!.Username);
        Assert.Equal("Sara", profile.FirstName);
        var change = new { currentPassword = "wrong", newPassword = "Updated2026!", confirmPassword = "Updated2026!" };
        Assert.Equal(BadRequest, (await client.PutAsJsonAsync("/api/auth/password", change)).StatusCode);
        Assert.Equal(NoContent, (await client.PutAsJsonAsync("/api/auth/password",
            change with { currentPassword = "Demo2026!" })).StatusCode);
        Assert.Equal(Unauthorized, (await client.GetAsync("/api/auth/me")).StatusCode);
        await Login(password: change.newPassword);
    }

    [Fact]
    public async Task CustomRoleIsNotAnApplicationPermission()
    {
        await Seed();
        await Login("desktop","test");
        using var added = await client.PostAsJsonAsync("/api/Roles", new { name = "Trener" });
        Assert.Equal(Created, added.StatusCode);
        var role = await added.Content.ReadFromJsonAsync<LookupDto>();
        using var account = await client.PostAsJsonAsync("/api/Users", new
        {
            username = "coach", email = "coach@example.invalid", firstName = "Ema", lastName = "Demo",
            password = "Demo2026!", roleId = role!.Id
        });
        Assert.Equal(BadRequest, account.StatusCode);
    }

    [Fact]
    public async Task AdminCanEditWithoutChangingPasswordAndDeactivate()
    {
        await Seed();
        await Login("desktop", "test");
        var added = await client.PostAsJsonAsync("/api/Users", new
        {
            username = "client", email = "client@example.invalid", firstName = "Ema", lastName = "Demo",
            password = "Demo2026!", roleId = 2
        });
        Assert.Equal(Created, added.StatusCode);
        var item = await added.Content.ReadFromJsonAsync<UserDto>();
        var url = $"/api/Users/{item!.Id}";
        var updated = await client.PutAsJsonAsync(url, new
            { firstName = "Sara", lastName = "Demo", email = item.Email, roleId = 2, active = true });
        Assert.Equal(OK, updated.StatusCode);
        var old = await Login();
        await Login("desktop", "test");
        Assert.Equal(Conflict, (await client.DeleteAsync("/api/Users/1")).StatusCode);
        Assert.Equal(NoContent, (await client.DeleteAsync(url)).StatusCode);
        client.DefaultRequestHeaders.Authorization = new("Bearer", old);
        Assert.Equal(Unauthorized, (await client.GetAsync("/api/auth/me")).StatusCode);
    }

    [Fact]
    public async Task ExpiredCodeCannotResetPassword()
    {
        await Seed();
        await Register();
        var result = await client.PostAsJsonAsync("/api/auth/login/email", new { email = "client@example.invalid" });
        Assert.Equal(Accepted, result.StatusCode);
        using var scope = app.Services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<SportlyContext>();
        var token = await db.ResetTokens.SingleAsync();
        Assert.NotEqual(mail.Code, token.TokenHash);
        token.ExpiresUtc = DateTime.UtcNow.AddMinutes(-1);
        await db.SaveChangesAsync();
        client.DefaultRequestHeaders.Add("X-Recovery-Code", mail.Code);
        var reset = new { newPassword = "Changed2026!", confirmPassword = "Changed2026!" };
        Assert.Equal(Unauthorized, (await client.PostAsJsonAsync("/api/auth/reset-password", reset)).StatusCode);
        await Login();
    }
}
