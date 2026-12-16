namespace Sportly.Services.Database;

public sealed class Notification
{
    public int Id { get; set; }
    public int UserId { get; set; }
    public int BookingId { get; set; }
    public required string Title { get; set; }
    public required string Body { get; set; }
    public DateTime CreatedUtc { get; set; }
    public DateTime? ReadUtc { get; set; }
    public Guid MessageKey { get; set; }
}
