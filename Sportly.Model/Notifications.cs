namespace Sportly.Model;

public sealed class NotificationSearch : BaseSearchObject
{
    public bool? Read { get; set; }
}

public record NotificationDto(int Id, int BookingId, string Title, string Body, DateTime CreatedUtc, DateTime? ReadUtc);
