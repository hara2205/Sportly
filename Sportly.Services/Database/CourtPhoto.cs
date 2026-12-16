namespace Sportly.Services.Database;

public sealed class CourtPhoto
{
    public int Id { get; set; }
    public int CourtId { get; set; }
    public required string Path { get; set; }
    public required string ThumbnailPath { get; set; }
    public bool IsPrimary { get; set; }
}
