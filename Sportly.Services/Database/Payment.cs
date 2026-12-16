namespace Sportly.Services.Database;

public sealed class Payment
{
    public int Id { get; set; }
    public int BookingId { get; set; }
    public int StatusId { get; set; }
    public Guid RequestKey { get; set; } = Guid.NewGuid();
    public string? OrderId { get; set; }
    public string? TransactionId { get; set; }
    public decimal Amount { get; set; }
    public DateTime CreatedUtc { get; set; }
    public DateTime? PaidUtc { get; set; }
    public int? RecordedById { get; set; }
    public DateTime? NextCheckUtc { get; set; }
    public byte[] Version { get; set; } = [];
}
