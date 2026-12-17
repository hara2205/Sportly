using System.ComponentModel.DataAnnotations;

namespace Sportly.Model;

public class CenterSearch : BaseSearchObject
{
    [Range(1,int.MaxValue)] public int? CityId { get; set; }
    public bool? Active { get; set; }
}

public sealed class CourtSearch : CenterSearch
{
    [Range(1,int.MaxValue)] public int? CenterId { get; set; }
    [Range(1,int.MaxValue)] public int? SportId { get; set; }
    [Range(0,99999999)] public decimal? MaxPrice { get; set; }
    [Range(0,5)] public decimal? MinRating { get; set; }
}

public sealed class CenterRequest
{
    [Range(1,int.MaxValue)] public int CityId { get; set; }
    [Required, StringLength(150, MinimumLength=2)] public required string Name { get; set; }
    [Required, StringLength(200, MinimumLength=3)] public required string Address { get; set; }
    public required bool Active { get; set; }
}

public sealed class CourtRequest
{
    [Range(1,int.MaxValue)] public int CenterId { get; set; }
    [Range(1,int.MaxValue)] public int SportId { get; set; }
    [Required, StringLength(120, MinimumLength=2)] public required string Name { get; set; }
    [Required, MaxLength(2000)] public required string Description { get; set; }
    public required bool Active { get; set; }
}

public sealed class AmenitiesRequest
{
    [Required, MaxLength(100)] public required int[] AmenityIds { get; set; }
}

public record CenterDto(int Id, int CityId, string City, string Name, string Address, bool Active);
public record CourtDto(int Id, int CenterId, string Center, int CityId, string City, int SportId,
    string Sport, string Name, string Description, bool Active, decimal? PriceFrom, double? AverageRating,
    int? PrimaryPhotoId);
public sealed class ReviewSearch : BaseSearchObject
{
    [Range(1, 5)] public int? Rating { get; set; }
    public bool MineOnly { get; set; }
}

public record ReviewDto(int Id, string FirstName, int Rating, string? Body, DateTime CreatedUtc, bool IsMine);
public record RatingCount(int Rating, int Count);
public record RatingSummary(int TotalCount, double? AverageRating, IReadOnlyList<RatingCount> Distribution);
