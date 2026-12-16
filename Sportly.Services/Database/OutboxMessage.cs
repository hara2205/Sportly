namespace Sportly.Services.Database;

public sealed class OutboxMessage
{
    public int Id { get; set; }
    public int BookingId { get; set; }
    public Guid MessageKey { get; set; }
    public required string EventType { get; set; }
    public required string Payload { get; set; }
    public DateTime CreatedUtc { get; set; }
    public DateTime AvailableUtc { get; set; }
    public DateTime? PublishedUtc { get; set; }
    public int Attempts { get; set; }
    public string? LastError { get; set; }
    public byte[] Version { get; set; } = [];
}
