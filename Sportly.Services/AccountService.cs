using System.Security.Cryptography;
using System.Text;
using Mapster;
using Microsoft.EntityFrameworkCore;
using Sportly.Model;
using Sportly.Services.Database;
using Crypt = BCrypt.Net.BCrypt;

namespace Sportly.Services;

public interface ICurrentUser { bool IsAdmin { get; } int Id { get; } }
public interface ITokenIssuer { (string Token, DateTime ExpiresUtc) Issue(User account, string role); }
public interface IRecoveryMail { bool Ready { get; } Task SendAsync(string address, string code, CancellationToken ct); }

public sealed class AccountService(SportlyContext db, TypeAdapterConfig maps, ICurrentUser current,
    ITokenIssuer tokens, IRecoveryMail mail)
{
    public async Task<ProfileDto> RegisterAsync(RegisterRequest input, CancellationToken ct)
    {
        AccountRules.ValidateProfile(input);
        string email = input.Email.Trim().ToLowerInvariant();
        if (await db.Users.AnyAsync(x => x.Username == input.Username || x.Email == email, ct))
            throw new ConflictException("Korisničko ime ili e-mail se već koristi.");
        int role = await db.Roles.Where(x => x.Name == Roles.Client).Select(x => x.Id).SingleAsync(ct);
        var user = new User
        {
            Username = input.Username, FirstName = input.FirstName.Trim(), LastName = input.LastName.Trim(),
            Email = email, RoleId = role, PasswordHash = AccountRules.PasswordHash(input.Password), Active = true,
            MinPrice = input.MinPrice, MaxPrice = input.MaxPrice
        };
        db.Users.Add(user);
        await db.SaveChangesAsync(ct);
        return user.Adapt<ProfileDto>(maps);
    }

    public async Task<LoginResponse> LoginAsync(LoginRequest input, CancellationToken ct)
    {
        var row = await (from u in db.Users.AsNoTracking()
                         join r in db.Roles on u.RoleId equals r.Id
                         where u.Username == input.Username && u.Active
                         select new { Account = u, Role = r.Name }).SingleOrDefaultAsync(ct);
        if (row == null || Encoding.UTF8.GetByteCount(input.Password) > 72 ||
            !Crypt.Verify(input.Password, row.Account.PasswordHash))
            throw new BusinessException("Neispravno korisničko ime ili lozinka.", 401);
        var result = tokens.Issue(row.Account, row.Role);
        return new(result.Token, result.ExpiresUtc, row.Role, row.Account.Adapt<ProfileDto>(maps));
    }

    private async Task<User> CurrentAsync(CancellationToken ct)
    {
        var id = current.Id;
        return await db.Users.SingleOrDefaultAsync(x => x.Id == id && x.Active, ct)
            ?? throw new BusinessException("Prijava je istekla.", 401);
    }

    public async Task<ProfileDto> ProfileAsync(CancellationToken ct) =>
        (await CurrentAsync(ct)).Adapt<ProfileDto>(maps);

    public async Task<ProfileDto> EditAsync(ProfileRequest input, CancellationToken ct)
    {
        AccountRules.ValidateProfile(input);
        var user = await CurrentAsync(ct);
        user.FirstName = input.FirstName.Trim();
        user.LastName = input.LastName.Trim();
        user.MinPrice = input.MinPrice;
        user.MaxPrice = input.MaxPrice;
        await db.SaveChangesAsync(ct);
        return user.Adapt<ProfileDto>(maps);
    }

    public async Task LogoutAsync(CancellationToken ct)
    {
        var user = await CurrentAsync(ct);
        user.SecurityStamp = Guid.NewGuid();
        await db.SaveChangesAsync(ct);
    }

    public async Task ChangePasswordAsync(ChangePasswordRequest input, CancellationToken ct)
    {
        var user = await CurrentAsync(ct);
        if (Encoding.UTF8.GetByteCount(input.CurrentPassword) > 72 ||
            !Crypt.Verify(input.CurrentPassword, user.PasswordHash))
            throw new BusinessException("Trenutna lozinka nije ispravna.");
        await ReplacePasswordAsync(user, input.NewPassword, ct);
    }

    private static string Digest(string code) =>
        Convert.ToHexString(SHA256.HashData(Encoding.UTF8.GetBytes(code)));

    public async Task RequestRecoveryAsync(RecoveryRequest input, CancellationToken ct)
    {
        if (!mail.Ready) throw new BusinessException("Slanje e-maila nije podešeno.", 503);
        var email = input.Email.Trim().ToLowerInvariant();
        var user = await db.Users.SingleOrDefaultAsync(x => x.Email == email && x.Active, ct);
        if (user == null) return;
        var now = DateTime.UtcNow;
        var code = Convert.ToHexString(RandomNumberGenerator.GetBytes(24));
        await RevokeCodesAsync(user.Id, now, ct);
        db.ResetTokens.Add(new ResetToken { UserId = user.Id, ExpiresUtc = now.AddMinutes(15), TokenHash = Digest(code) });
        await db.SaveChangesAsync(ct);
        await mail.SendAsync(user.Email, code, ct);
    }

    public async Task<int?> VerifyRecoveryAsync(string code, CancellationToken ct)
    {
        var hash = Digest(code);
        var now = DateTime.UtcNow;
        return await db.ResetTokens.Where(t => t.TokenHash == hash && t.UsedUtc == null && t.ExpiresUtc > now)
            .Select(t => (int?)t.UserId).SingleOrDefaultAsync(ct);
    }

    public async Task ResetPasswordAsync(NewPasswordRequest input, string code, CancellationToken ct)
    {
        var user = await CurrentAsync(ct);
        var hash = Digest(code);
        var now = DateTime.UtcNow;
        var token = await db.ResetTokens.SingleOrDefaultAsync(x => x.UserId == user.Id &&
            x.TokenHash == hash && x.UsedUtc == null && x.ExpiresUtc > now, ct)
            ?? throw new BusinessException("Kod je istekao ili je već iskorišten.", 401);
        token.UsedUtc = now;
        await ReplacePasswordAsync(user, input.NewPassword, ct);
    }

    private async Task RevokeCodesAsync(int id, DateTime now, CancellationToken ct)
    {
        var active = await db.ResetTokens.Where(x => x.UserId == id && x.UsedUtc == null && x.ExpiresUtc > now)
            .ToListAsync(ct);
        foreach (var token in active) token.UsedUtc = now;
    }

    private async Task ReplacePasswordAsync(User user, string password, CancellationToken ct)
    {
        user.PasswordHash = AccountRules.PasswordHash(password);
        user.SecurityStamp = Guid.NewGuid();
        await RevokeCodesAsync(user.Id, DateTime.UtcNow, ct);
        await db.SaveChangesAsync(ct);
    }
}
