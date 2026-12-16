using System.ComponentModel.DataAnnotations;
using System.Text.Json.Serialization;

namespace Sportly.Model;

public static class PaymentMethods { public const int PayPal = 1, Cash = 2; }
public static class PaymentStates { public const int Pending = 1, Paid = 2, Failed = 3, Voided = 4; }
public static class RefundStates { public const int Pending = 1, Refunded = 2, Failed = 3; }

[JsonUnmappedMemberHandling(JsonUnmappedMemberHandling.Disallow)]
public sealed class BookingRequest
{
    [Range(1,int.MaxValue)] public required int TimeSlotId { get; set; }
    [Range(1,2)] public int MethodId { get; set; } = PaymentMethods.PayPal;
}

public sealed class BookingSearch : BaseSearchObject
{
    [Range(1,4)] public int? StatusId { get; set; }
    [Range(1,int.MaxValue)] public int? CenterId { get; set; }
    [Range(1,int.MaxValue)] public int? CourtId { get; set; }
    [MaxLength(100)] public string? Client { get; set; }
    public DateOnly? From { get; set; }
    public DateOnly? Through { get; set; }
}

public sealed class ReasonRequest
{
    [MaxLength(500)] public string? Reason { get; set; }
}

public sealed class ReviewRequest
{
    [Range(1,5)] public required int Rating { get; set; }
    [MaxLength(1500)] public string? Body { get; set; }
}

public sealed class BookingDto
{
    public int Id { get; init; }
    public int TimeSlotId { get; init; }
    public int CourtId { get; init; }
    public required string Court { get; init; }
    public int? PrimaryPhotoId { get; init; }
    public required string Center { get; init; }
    public required string Client { get; init; }
    public int StatusId { get; init; }
    public int MethodId { get; init; }
    public decimal QuotedAmount { get; init; }
    public DateTime CreatedUtc { get; set; }
    public DateTime StartUtc { get; set; }
    public DateTime EndUtc => StartUtc.AddHours(1);
    public DateTime? HoldUntilUtc { get; set; }
    public bool IsPaid { get; init; }
    public int? RefundStatusId { get; init; }
    public bool HasReview { get; init; }
    public string[] AllowedActions { get; set; } = [];
}

public record BookingEventDto(int Id, int? FromStatusId, int ToStatusId, string? Actor,
    DateTime AtUtc, string Description, bool IsRejection, string? Reason);
