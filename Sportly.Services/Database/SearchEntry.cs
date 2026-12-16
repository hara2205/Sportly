namespace Sportly.Services.Database;

public sealed class SearchEntry
{
    public int Id { get; set; }
    public int UserId { get; set; }
    public string? Query { get; set; }
    public int? CityId { get; set; }
    public int? SportId { get; set; }
    public decimal? MaxPrice { get; set; }
    public decimal? MinRating { get; set; }
    public DateTime CreatedUtc { get; set; }
}
