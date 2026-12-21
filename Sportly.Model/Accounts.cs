using System.ComponentModel.DataAnnotations;
using System.Text.Json.Serialization;

namespace Sportly.Model;

public class LoginRequest
{
    [Required, MaxLength(60)] public required string Username { get; set; }
    [Required, MaxLength(72)] public required string Password { get; set; }
}

public class ProfileRequest
{
    [Required, StringLength(80, MinimumLength = 2)] public required string FirstName { get; set; }
    [Required, StringLength(80, MinimumLength = 2)] public required string LastName { get; set; }
    [Range(0, 99999999)] public decimal? MinPrice { get; set; }
    [Range(0, 99999999)] public decimal? MaxPrice { get; set; }
}

[JsonUnmappedMemberHandling(JsonUnmappedMemberHandling.Disallow)]
public class RegisterRequest : ProfileRequest
{
    [Required, RegularExpression("^[A-Za-z0-9_.-]{3,60}$")] public required string Username { get; set; }
    [Required, EmailAddress, MaxLength(254)] public required string Email { get; set; }
    [Required, StringLength(72, MinimumLength = 8)] public required string Password { get; set; }
}

public sealed class RecoveryRequest
{
    [Required, EmailAddress, MaxLength(254)] public required string Email { get; set; }
}

public class NewPasswordRequest
{
    [Required, StringLength(72, MinimumLength = 8)] public required string NewPassword { get; set; }
    [Required, Compare(nameof(NewPassword))] public required string ConfirmPassword { get; set; }
}

public sealed class ChangePasswordRequest : NewPasswordRequest
{
    [Required, MaxLength(72)] public required string CurrentPassword { get; set; }
}

public class ProfileDto
{
    public int Id { get; init; }
    public required string Username { get; init; }
    public required string Email { get; init; }
    public required string FirstName { get; init; }
    public required string LastName { get; init; }
    public string? PhotoPath { get; init; }
    public decimal? MinPrice { get; init; }
    public decimal? MaxPrice { get; init; }
}

public record LoginResponse(string Token, DateTime ExpiresUtc, string Role, ProfileDto Profile);

public sealed class UserSearch : BaseSearchObject
{
    [Range(1, int.MaxValue)] public int? RoleId { get; set; }
    public bool? Active { get; set; }
}

public sealed class UserDto : ProfileDto
{
    public bool HasPhoto { get; init; }
    public int RoleId { get; init; }
    public bool Active { get; init; }
}

public sealed class AdminCreateRequest : RegisterRequest
{
    [Range(1, int.MaxValue)] public int RoleId { get; set; }
}

public sealed class AdminUpdateRequest : ProfileRequest
{
    [Required, EmailAddress, MaxLength(254)] public required string Email { get; set; }
    [Range(1, int.MaxValue)] public int RoleId { get; set; }
    public required bool Active { get; set; }
    [StringLength(72, MinimumLength = 8)] public string? NewPassword { get; set; }
    [Compare(nameof(NewPassword))] public string? ConfirmPassword { get; set; }
}
