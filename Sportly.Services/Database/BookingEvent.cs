namespace Sportly.Services.Database;

public sealed class BookingEvent
{
    public int Id { get; set; }
    public int BookingId { get; set; }
    public int? FromStatusId { get; set; }
    public int ToStatusId { get; set; }
    public int? ActorId { get; set; }
    public DateTime AtUtc { get; set; }
    public required string Description { get; set; }
    public bool IsRejection { get; set; }
    public string? Reason { get; set; }
}
