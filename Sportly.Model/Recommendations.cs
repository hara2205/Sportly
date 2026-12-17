using System.ComponentModel.DataAnnotations;

namespace Sportly.Model;

public sealed class FavoriteSportsRequest
{
    [Required, MaxLength(100)] public required int[] SportIds { get; init; }
}

public record RecommendationReason(string Feature, string Explanation, double Contribution);
public record RecommendedCourt(CourtDto Court, double? Similarity, IReadOnlyList<RecommendationReason> Reasons);
public record RecommendationPage(IReadOnlyList<RecommendedCourt> Items, int Page, int PageSize,
    int? TotalCount, bool HasProfile, string? Guidance);
