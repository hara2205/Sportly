namespace Sportly.Model;

public record CheckoutDto(int BookingId, string OrderId, string? ApprovalUrl, string Status, decimal Amount, string Currency);
public record SettlementDto(int BookingId, int BookingStatusId, int PaymentStatusId, decimal Amount,
    string Currency, string? TransactionId, int? RefundStatusId, string? RefundId);
