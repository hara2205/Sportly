using Mapster;
using Microsoft.EntityFrameworkCore;
using Sportly.Model;
using Sportly.Services.Database;

namespace Sportly.Services;

public sealed class UserService(SportlyContext db, TypeAdapterConfig maps, ICurrentUser actor)
    : BaseCRUDService<User,UserDto,UserSearch,AdminCreateRequest,AdminUpdateRequest>(db,maps)
{
    protected override IQueryable<User> Filter(IQueryable<User> query, UserSearch search)
    {
        if (search.Active.HasValue) query = query.Where(u => u.Active == search.Active);
        if (search.RoleId.HasValue) query = query.Where(u => u.RoleId == search.RoleId);
        var text = search.Query?.Trim();
        if (!string.IsNullOrEmpty(text))
            query = query.Where(u => u.Username.Contains(text) || u.Email.Contains(text) ||
                u.FirstName.Contains(text) || u.LastName.Contains(text));
        return query;
    }

    private async Task ValidateAsync(ProfileRequest request, int roleId, string email, int id, CancellationToken ct)
    {
        AccountRules.ValidateProfile(request);
        if (!await Db.Roles.AnyAsync(r => r.Id == roleId && (r.Name == Roles.Admin || r.Name == Roles.Client), ct))
            throw new BusinessException("Računu možete dodijeliti samo ulogu Admin ili Client.");
        if (await Set.AnyAsync(u => u.Email == email && u.Id != id, ct))
            throw new ConflictException("E-mail je već u upotrebi.");
    }

    protected override async Task<User> CreateAsync(AdminCreateRequest input, CancellationToken ct)
    {
        var email = input.Email.Trim().ToLowerInvariant();
        await ValidateAsync(input, input.RoleId, email, 0, ct);
        if (await Set.AnyAsync(u => u.Username == input.Username, ct))
            throw new ConflictException("Korisničko ime je već u upotrebi.");
        return new User
        {
            FirstName = input.FirstName.Trim(), LastName = input.LastName.Trim(), Username = input.Username,
            Email = email, PasswordHash = AccountRules.PasswordHash(input.Password), RoleId = input.RoleId,
            Active = true, MinPrice = input.MinPrice, MaxPrice = input.MaxPrice
        };
    }

    private void EnsureOtherUser(User user)
    {
        if (actor.Id == user.Id)
            throw new ConflictException("Za svoj račun koristite postavke profila.");
    }

    private async Task RevokeAsync(User user, CancellationToken ct)
    {
        user.SecurityStamp = Guid.NewGuid();
        var now = DateTime.UtcNow;
        var codes = await Db.ResetTokens.Where(t => t.UserId == user.Id && t.UsedUtc == null && t.ExpiresUtc > now)
            .ToListAsync(ct);
        foreach (var code in codes) code.UsedUtc = now;
    }

    protected override async Task ApplyAsync(User user, AdminUpdateRequest input, CancellationToken ct)
    {
        EnsureOtherUser(user);
        var email = input.Email.Trim().ToLowerInvariant();
        await ValidateAsync(input, input.RoleId, email, user.Id, ct);
        if (input.NewPassword != null) user.PasswordHash = AccountRules.PasswordHash(input.NewPassword);
        if (input.NewPassword != null || user.Email != email || user.Active != input.Active || user.RoleId != input.RoleId)
            await RevokeAsync(user, ct);
        user.Email = email;
        user.RoleId = input.RoleId;
        user.Active = input.Active;
        user.FirstName = input.FirstName.Trim();
        user.LastName = input.LastName.Trim();
        user.MinPrice = input.MinPrice;
        user.MaxPrice = input.MaxPrice;
    }

    protected override async Task RemoveAsync(User user, CancellationToken ct)
    {
        EnsureOtherUser(user);
        user.Active = false;
        await RevokeAsync(user, ct);
    }
}
