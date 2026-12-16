namespace Sportly.Services.Database;

public sealed class Refund
{
    public int Id { get; set; }
    public int PaymentId { get; set; }
    public int StatusId { get; set; }
    public int? RequestedById { get; set; }
    public bool IsAutomatic { get; set; }
    public Guid RequestKey { get; set; }
    public string? ProviderRefundId { get; set; }
    public decimal Amount { get; set; }
    public required string Reason { get; set; }
    public DateTime RequestedUtc { get; set; }
    public DateTime? RefundedUtc { get; set; }
    public DateTime? NextCheckUtc { get; set; }
    public byte[] Version { get; set; } = [];
}
