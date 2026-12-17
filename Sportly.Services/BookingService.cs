using Microsoft.EntityFrameworkCore;
using Sportly.Model;
using Sportly.Services.BookingStateMachine;
using Sportly.Services.Catalog;
using Sportly.Services.Database;
using static Sportly.Model.BookingStates;

namespace Sportly.Services;

public sealed class BookingService(SportlyContext db, BookingQueries queries, BookingExpiry expiry,
    ICurrentUser actor, TimeProvider clock)
{
    public async Task<BookingDto> CreateAsync(BookingRequest request, CancellationToken ct)
    {
        await using var tx = await db.BeginCatalogAsync(ct);
        // Serialize competing requests for one slot before checking its current occupancy.
        var slots = db.Database.IsSqlServer()
            ? db.TimeSlots.FromSqlInterpolated($"SELECT * FROM [TimeSlot] WITH (UPDLOCK,HOLDLOCK) WHERE Id = {request.TimeSlotId}")
            : db.TimeSlots.AsQueryable();
        var slot = await (from s in slots
                          join c in db.VisibleCourts(false) on s.CourtId equals c.Id
                          join r in db.Rates on s.RateId equals r.Id
                          where s.Id == request.TimeSlotId
                          select new { s.Id, s.StartUtc, s.Enabled, r.HourlyPrice })
                          .SingleOrDefaultAsync(ct) ?? throw new NotFoundException();
        var now = clock.GetUtcNow().UtcDateTime;
        if (!slot.Enabled || slot.StartUtc <= now) throw new ConflictException("Termin nije dostupan.");
        await expiry.ReleaseAsync(slot.Id, now, ct);
        var end = slot.StartUtc.AddHours(1);
        var start = slot.StartUtc.AddHours(-1);
        var conflicts = from b in db.Bookings.Where(b => b.StatusId != Cancelled) join s in db.TimeSlots on b.TimeSlotId equals s.Id
                        where s.Id == slot.Id || (b.UserId == actor.Id && s.StartUtc > start && s.StartUtc < end &&
                            (b.StatusId != Pending || b.HoldUntilUtc == null || b.HoldUntilUtc > now))
                        select b.Id;
        if (await conflicts.AnyAsync(ct))
            throw new ConflictException("Termin je zauzet ili se preklapa s vašom rezervacijom.");
        var hold = now.AddMinutes(15);
        var booking = new Booking { TimeSlotId = slot.Id, UserId = actor.Id, MethodId = request.MethodId,
            StatusId = Pending, CreatedUtc = now, QuotedAmount = slot.HourlyPrice,
            HoldUntilUtc = request.MethodId == PaymentMethods.PayPal && hold < slot.StartUtc ? hold : slot.StartUtc };
        db.Add(booking);
        await db.SaveChangesAsync(ct);
        db.Record(booking, null, actor.Id, now, "BookingCreated", "Zahtjev za rezervaciju je zaprimljen.");
        await db.SaveChangesAsync(ct);
        if (tx != null) await tx.CommitAsync(ct);
        return await queries.GetAsync(booking.Id, ct);
    }

    public Task<BookingDto> ConfirmAsync(int id, CancellationToken ct) => ChangeAsync(id, ActionType.Confirm, ct);
    public Task<BookingDto> RejectAsync(int id, ReasonRequest request, CancellationToken ct) =>
        ChangeAsync(id, ActionType.Reject, ct, request.Reason);
    public Task<BookingDto> CancelAsync(int id, ReasonRequest request, CancellationToken ct) =>
        ChangeAsync(id, ActionType.Cancel, ct, request.Reason);
    public Task<BookingDto> CashAsync(int id, CancellationToken ct) => ChangeAsync(id, ActionType.RecordCash, ct);
    public Task<BookingDto> CompleteAsync(int id, CancellationToken ct) => ChangeAsync(id, ActionType.Complete, ct);
    public Task<BookingDto> ReviewAsync(int id, ReviewRequest request, CancellationToken ct) =>
        ChangeAsync(id, ActionType.Review, ct, review: request);

    private async Task<BookingDto> ChangeAsync(int id, ActionType action, CancellationToken ct,
        string? reason = null, ReviewRequest? review = null)
    {
        await using var tx = await db.BeginCatalogAsync(ct);
        var booking = await queries.Visible.SingleOrDefaultAsync(b => b.Id == id, ct) ?? throw new NotFoundException();
        var dto = await queries.GetAsync(id, ct);
        var now = clock.GetUtcNow().UtcDateTime;
        int previous = booking.StatusId;
        int next = BaseBookingState.GetBookingState(previous).Transition(dto, action, actor.IsAdmin, now);
        reason = string.IsNullOrWhiteSpace(reason) ? null : reason.Trim();
        if (actor.IsAdmin && action is ActionType.Reject or ActionType.Cancel && reason == null)
            throw new BusinessException("Administrator mora navesti razlog odbijanja ili otkazivanja.");
        string description;
        switch (action)
        {
            case ActionType.Confirm:
                description = "Rezervacija je potvrđena. Plaćanje u objektu.";
                break;
            case ActionType.Reject:
            case ActionType.Cancel:
                description = action == ActionType.Reject ? "Zahtjev je odbijen." : "Rezervacija je otkazana.";
                var payment = await db.Payments.SingleOrDefaultAsync(p => p.BookingId == id &&
                    (p.StatusId == PaymentStates.Paid || p.StatusId == PaymentStates.Pending), ct);
                if (payment?.StatusId == PaymentStates.Pending) payment.StatusId = PaymentStates.Voided;
                if (payment?.StatusId == PaymentStates.Paid)
                {
                    db.Add(new Refund { PaymentId = payment.Id, StatusId = RefundStates.Pending,
                        Amount = payment.Amount, RequestedById = actor.Id, RequestedUtc = now,
                        IsAutomatic = booking.MethodId == PaymentMethods.PayPal, RequestKey = Guid.NewGuid(),
                        NextCheckUtc = booking.MethodId == PaymentMethods.PayPal ? now : null,
                        Reason = reason ?? "Otkazivanje na zahtjev klijenta" });
                    description += " Povrat je zatražen.";
                }
                break;
            case ActionType.RecordCash:
                db.Add(new Payment { BookingId = id, StatusId = PaymentStates.Paid, Amount = booking.QuotedAmount,
                    CreatedUtc = now, PaidUtc = now, RecordedById = actor.Id });
                description = "Evidentirano je gotovinsko plaćanje.";
                break;
            case ActionType.Complete:
                description = "Termin je završen.";
                break;
            case ActionType.Review:
                db.Add(new Review { BookingId = id, Rating = review!.Rating, Body = string.IsNullOrWhiteSpace(review.Body) ? null : review.Body.Trim(), CreatedUtc = now });
                description = "Recenzija je objavljena.";
                break;
            default: throw new BusinessException("Nepoznata radnja.");
        }
        booking.StatusId = next;
        db.Record(booking, previous, actor.Id, now, $"Booking{action}", description, reason, action == ActionType.Reject);
        await db.SaveChangesAsync(ct);
        if (tx != null) await tx.CommitAsync(ct);
        return await queries.GetAsync(id, ct);
    }
}
