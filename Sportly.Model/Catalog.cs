using System.ComponentModel.DataAnnotations;

namespace Sportly.Model;

public static class Roles
{
    public const string Admin = "Admin", Client = "Client";
}

public class BaseSearchObject
{
    [Range(1, 1000000)] public int Page { get; set; } = 1;
    [Range(1, 100)] public int PageSize { get; set; } = 10;
    public bool IncludeTotalCount { get; set; }
    [MaxLength(100)] public string? Query { get; set; }
}

public record PageResult<T>(IReadOnlyList<T> Items, int Page, int PageSize, int? TotalCount);
public sealed class LookupDto { public int Id { get; init; } public required string Name { get; init; } public string? Code { get; init; } }
public class LookupRequest
{
    [Required, StringLength(100, MinimumLength = 2)] public required string Name { get; set; }
    [RegularExpression("^[A-Za-z][A-Za-z0-9_]{1,23}$")] public string? Code { get; set; }
}
