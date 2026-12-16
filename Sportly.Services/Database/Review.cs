namespace Sportly.Services.Database;

public sealed class Review
{
    public int Id { get; set; }
    public int BookingId { get; set; }
    public int Rating { get; set; }
    public string? Body { get; set; }
    public DateTime CreatedUtc { get; set; }
}
