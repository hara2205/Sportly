using Sportly.Model;
using static Sportly.Model.BookingStates;

namespace Sportly.Services.BookingStateMachine;

internal enum ActionType { Confirm, Reject, Cancel, PayPal, RecordCash, Complete, Review }

internal abstract class BaseBookingState
{
    public static BaseBookingState GetBookingState(int id) => id switch
    {
        Pending => new PendingBookingState(),
        Confirmed => new ConfirmedBookingState(),
        Completed => new CompletedBookingState(),
        Cancelled => new CancelledBookingState(),
        _ => throw new ConflictException("Nepoznato stanje rezervacije.")
    };

    public virtual IEnumerable<ActionType> GetAllowedActions(BookingDto booking, bool admin, DateTime now) => [];

    public virtual int VerifiedCapture(DateTime? holdUntil, DateTime now) =>
        throw new ConflictException("Rezervacija ne prihvata dodatnu uplatu.");

    public virtual int Expire() => throw new ConflictException("Samo zahtjev na čekanju može isteći.");

    protected static bool CanCancel(BookingDto booking, bool admin, DateTime now) =>
        admin ? now < booking.StartUtc : booking.StartUtc - now >= TimeSpan.FromHours(24);

    public int Transition(BookingDto booking, ActionType action, bool admin, DateTime now)
    {
        if (!GetAllowedActions(booking, admin, now).Contains(action))
        {
            if (action == ActionType.Cancel && !admin && booking.StatusId is Pending or Confirmed &&
                !CanCancel(booking, false, now))
                throw new ConflictException("Otkazivanje je moguće najkasnije 24 sata prije početka termina.");
            throw new ConflictException("Radnja nije dozvoljena za trenutno stanje ili vrijeme termina.");
        }
        return action switch
        {
            ActionType.Confirm => Confirmed,
            ActionType.Complete => Completed,
            ActionType.Cancel or ActionType.Reject => Cancelled,
            ActionType.Review or ActionType.RecordCash => booking.StatusId,
            _ => throw new ConflictException("Nedozvoljena radnja.")
        };
    }
}

internal sealed class PendingBookingState : BaseBookingState
{
    public override int VerifiedCapture(DateTime? holdUntil, DateTime now) =>
        holdUntil > now ? Confirmed : Cancelled;

    public override int Expire() => Cancelled;

    public override IEnumerable<ActionType> GetAllowedActions(BookingDto b, bool admin, DateTime now)
    {
        if (now >= b.StartUtc || b.HoldUntilUtc <= now) yield break;
        if (!admin && b.MethodId == PaymentMethods.PayPal && !b.IsPaid) yield return ActionType.PayPal;
        if (admin)
        {
            if (b.MethodId == PaymentMethods.Cash && !b.IsPaid) yield return ActionType.Confirm;
            yield return ActionType.Reject;
        }
        if (CanCancel(b, admin, now)) yield return ActionType.Cancel;
    }
}

internal sealed class ConfirmedBookingState : BaseBookingState
{
    public override IEnumerable<ActionType> GetAllowedActions(BookingDto b, bool admin, DateTime now)
    {
        if (CanCancel(b, admin, now)) yield return ActionType.Cancel;
        if (admin && b.MethodId == PaymentMethods.Cash && !b.IsPaid) yield return ActionType.RecordCash;
        if (admin && b.IsPaid && now >= b.EndUtc) yield return ActionType.Complete;
    }
}

internal sealed class CompletedBookingState : BaseBookingState
{
    public override IEnumerable<ActionType> GetAllowedActions(BookingDto b, bool admin, DateTime now)
    {
        if (!admin && !b.HasReview && now >= b.EndUtc) yield return ActionType.Review;
    }
}

internal sealed class CancelledBookingState : BaseBookingState
{
    public override int VerifiedCapture(DateTime? holdUntil, DateTime now) => Cancelled;
}
