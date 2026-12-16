using Microsoft.EntityFrameworkCore;
using System.Text.Json;
using Sportly.Model;
using Sportly.Services.BookingStateMachine;
using Sportly.Services.Database;

namespace Sportly.Services;

internal static class BookingEvents
{
    internal static void Record(this SportlyContext db, Booking booking, int? previous, int? actorId,
        DateTime now, string kind, string description, string? reason = null, bool rejected = false)
    {
        db.BookingEvents.Add(new BookingEvent { BookingId = booking.Id, FromStatusId = previous,
            ToStatusId = booking.StatusId, ActorId = actorId, AtUtc = now, Description = description,
            IsRejection = rejected, Reason = reason });
        var key = Guid.NewGuid();
        db.Notifications.Add(new Notification { BookingId = booking.Id, UserId = booking.UserId,
            Title = $"Rezervacija #{booking.Id}", Body = reason == null ? description : $"{description} {reason}",
            CreatedUtc = now, MessageKey = key });
        db.OutboxMessages.Add(new OutboxMessage { BookingId = booking.Id, EventType = kind,
            MessageKey = key, CreatedUtc = now, AvailableUtc = now,
            Payload = JsonSerializer.Serialize(new { booking.Id, booking.UserId, booking.StatusId, reason }) });
    }
}

public sealed class BookingExpiry(SportlyContext db, TimeProvider clock)
{
    public async Task<int> RunAsync(CancellationToken ct) => await ReleaseAsync(null, clock.GetUtcNow().UtcDateTime, ct);

    internal async Task<int> ReleaseAsync(int? slotId, DateTime now, CancellationToken ct)
    {
        var expired = await db.Bookings.Where(b => b.StatusId == BookingStates.Pending &&
            (!slotId.HasValue || b.TimeSlotId == slotId) &&
            !db.Payments.Any(p => p.BookingId == b.Id && p.StatusId == PaymentStates.Paid) &&
            (b.HoldUntilUtc <= now ||
            db.TimeSlots.Any(s => s.Id == b.TimeSlotId && s.StartUtc <= now)))
            .OrderBy(b => b.Id).Take(100).ToListAsync(ct);
        if (expired.Count == 0) return 0;
        var ids = expired.Select(b => b.Id).ToArray();
        var payments = await db.Payments.Where(p => ids.Contains(p.BookingId) &&
            (p.StatusId == PaymentStates.Pending || p.StatusId == PaymentStates.Paid)).ToListAsync(ct);
        foreach (var b in expired)
        {
            var payment = payments.SingleOrDefault(p => p.BookingId == b.Id);
            if (payment?.StatusId == PaymentStates.Paid)
                throw new ConflictException("Plaćena rezervacija zahtijeva provjeru prije isteka.");
            if (payment != null) payment.StatusId = PaymentStates.Voided;
            b.StatusId = BaseBookingState.GetBookingState(b.StatusId).Expire();
            db.Record(b, BookingStates.Pending, null, now, "BookingExpired",
                b.MethodId == PaymentMethods.PayPal ? "Isteklo je vrijeme za uplatu." : "Termin je počeo bez potvrde.");
        }
        await db.SaveChangesAsync(ct);
        return expired.Count;
    }
}
