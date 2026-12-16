namespace Sportly.Services.Database;

public sealed class Booking
{
    public int Id { get; set; }
    public int UserId { get; set; }
    public int TimeSlotId { get; set; }
    public int StatusId { get; set; }
    public int MethodId { get; set; }
    public DateTime CreatedUtc { get; set; }
    public DateTime? HoldUntilUtc { get; set; }
    public decimal QuotedAmount { get; set; }
    public byte[] Version { get; set; } = [];
}
