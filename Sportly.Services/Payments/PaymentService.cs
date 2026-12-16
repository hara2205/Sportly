using Microsoft.EntityFrameworkCore;
using Sportly.Model;
using Sportly.Services.BookingStateMachine;
using Sportly.Services.Catalog;
using Sportly.Services.Database;

namespace Sportly.Services.Payments;

public sealed class PaymentService(SportlyContext db, BookingQueries queries, SandboxGateway gateway,
    TimeProvider clock, ICurrentUser actor)
{
    private DateTime Now => clock.GetUtcNow().UtcDateTime;

    private async Task<Booking> VisibleAsync(int id, CancellationToken ct) =>
        await queries.Visible.SingleOrDefaultAsync(b => b.Id == id, ct) ?? throw new NotFoundException();

    private void RequireOpen(Booking b)
    {
        if (b.MethodId != PaymentMethods.PayPal || b.StatusId != BookingStates.Pending || b.HoldUntilUtc == null ||
            b.HoldUntilUtc <= Now) throw new ConflictException("Rezervacija nije otvorena za PayPal plaćanje.");
    }

    private static void CheckDemo(Payment p)
    {
        if (p.OrderId?.StartsWith("DEMO-", StringComparison.Ordinal) == true ||
            p.TransactionId?.StartsWith("DEMO-", StringComparison.Ordinal) == true)
            throw new ConflictException("Demonstracijska uplata se ne šalje PayPalu. Kreirajte novu rezervaciju.");
    }

    public async Task<CheckoutDto> CheckoutAsync(int id, CancellationToken ct)
    {
        Payment payment;
        await using (var tx = await db.BeginCatalogAsync(ct))
        {
            var booking = await VisibleAsync(id,ct);
            RequireOpen(booking);
            gateway.RequireSetup(true);
            var open = await db.Payments.SingleOrDefaultAsync(p => p.BookingId == id &&
                (p.StatusId == PaymentStates.Pending || p.StatusId == PaymentStates.Paid), ct);
            if (open?.StatusId == PaymentStates.Paid) throw new ConflictException("Rezervacija je već plaćena.");
            payment = open ?? new Payment { BookingId = id, Amount = booking.QuotedAmount,
                StatusId = PaymentStates.Pending, CreatedUtc = Now };
            if (open == null)
            {
                db.Add(payment);
                await db.SaveChangesAsync(ct);
            }
            if (tx != null) await tx.CommitAsync(ct);
        }
        CheckDemo(payment);
        var order = payment.OrderId == null
            ? await gateway.CreateAsync(payment.RequestKey,payment.Amount,ct)
            : await gateway.ReadAsync(payment.OrderId,payment.RequestKey,payment.Amount,ct);
        if (payment.OrderId == null)
        {
            payment.OrderId = order.Id;
            await db.SaveChangesAsync(ct);
        }
        return new(id,order.Id,order.ApprovalUrl,order.Status,payment.Amount,SandboxGateway.Currency);
    }

    public async Task<SettlementDto> CaptureAsync(int id, CancellationToken ct)
    {
        var booking = await VisibleAsync(id,ct);
        if (booking.MethodId != PaymentMethods.PayPal) throw new ConflictException("Ovo nije PayPal rezervacija.");
        var payment = await db.Payments.SingleOrDefaultAsync(p => p.BookingId == id &&
            (p.StatusId == PaymentStates.Pending || p.StatusId == PaymentStates.Paid),ct)
            ?? throw new ConflictException("Prvo pokrenite plaćanje.");
        CheckDemo(payment);
        if (payment.StatusId == PaymentStates.Paid) return await StatusAsync(id,ct);
        RequireOpen(booking);
        if (payment.OrderId == null) throw new ConflictException("Narudžba još nije kreirana.");
        var order = await gateway.ReadAsync(payment.OrderId,payment.RequestKey,payment.Amount,ct);
        if (order.CaptureId == null)
        {
            if (order.Status != "APPROVED") throw new ConflictException("Kupac još nije odobrio plaćanje.");
            await db.Entry(booking).ReloadAsync(ct);
            RequireOpen(booking);
            // Persist the recovery check before sending a potentially irreversible request.
            payment.NextCheckUtc = Now.AddMinutes(1);
            await db.SaveChangesAsync(ct);
            try
            {
                order = await gateway.CaptureAsync(order.Id,payment.RequestKey,payment.Amount,ct);
            }
            catch (CaptureBlockedException)
            {
                var verified = await gateway.ReadAsync(order.Id,payment.RequestKey,payment.Amount,ct);
                if (verified.CaptureId != null)
                    await ApplyCaptureAsync(payment.Id,verified,ct);
                else
                {
                    payment.NextCheckUtc = null;
                    payment.StatusId = PaymentStates.Failed;
                    db.Record(booking,booking.StatusId,null,Now,"PayPalFailed",
                        "PayPal je odbio naplatu (COMPLIANCE_VIOLATION).");
                    await db.SaveChangesAsync(ct);
                }
                throw;
            }
        }
        await ApplyCaptureAsync(payment.Id, order, ct);
        return await StatusAsync(id,ct);
    }

    internal async Task CheckPaymentAsync(int paymentId, CancellationToken ct)
    {
        var p = await db.Payments.SingleAsync(x => x.Id == paymentId,ct);
        if (p.OrderId == null || p.NextCheckUtc == null || p.NextCheckUtc > Now) return;
        CheckDemo(p);
        p.NextCheckUtc = Now.AddMinutes(5);
        await db.SaveChangesAsync(ct);
        var order = await gateway.ReadAsync(p.OrderId,p.RequestKey,p.Amount,ct);
        await ApplyCaptureAsync(p.Id,order,ct);
    }

    private async Task ApplyCaptureAsync(int paymentId, SandboxOrder order, CancellationToken ct)
    {
        db.ChangeTracker.Clear();
        await using var tx = await db.BeginCatalogAsync(ct);
        var p = await db.Payments.SingleAsync(x => x.Id == paymentId,ct);
        if (p.StatusId == PaymentStates.Paid) return;
        var b = await db.Bookings.SingleAsync(x => x.Id == p.BookingId,ct);
        var now = Now;
        if (p.OrderId != order.Id || b.MethodId != PaymentMethods.PayPal || b.QuotedAmount != p.Amount)
            throw new ConflictException("Lokalna narudžba se promijenila.");
        p.NextCheckUtc = null;
        if (order.Status == "COMPLETED" && order.CaptureStatus == "COMPLETED" && order.CaptureId != null)
        {
            p.TransactionId = order.CaptureId;
            p.StatusId = PaymentStates.Paid;
            p.PaidUtc = now;
            var old = b.StatusId;
            b.StatusId = BaseBookingState.GetBookingState(old).VerifiedCapture(b.HoldUntilUtc, now);
            if (b.StatusId == BookingStates.Cancelled)
            {
                db.Add(new Refund { PaymentId = p.Id, StatusId = RefundStates.Pending, IsAutomatic = true,
                    RequestKey = Guid.NewGuid(), Amount = p.Amount, RequestedUtc = now, NextCheckUtc = now,
                    Reason = "PayPal naplata je potvrđena nakon isteka ili otkazivanja." });
                db.Record(b,old,null,now,"LatePayment","Zakašnjela uplata je evidentirana. Zatražen je povrat.");
            }
            else db.Record(b,old,null,now,"PayPalPaid","PayPal uplata i rezervacija su potvrđene.");
        }
        else if (order.CaptureStatus is "DECLINED" or "DENIED" or "FAILED" || order.Status == "VOIDED")
        {
            p.StatusId = PaymentStates.Failed;
            db.Record(b,b.StatusId,null,now,"PayPalFailed","PayPal naplata nije uspjela.");
        }
        else if (order.CaptureId != null || now < p.CreatedUtc.AddHours(24))
            p.NextCheckUtc = now.AddMinutes(2);
        await db.SaveChangesAsync(ct);
        if (tx != null) await tx.CommitAsync(ct);
    }

    public async Task<SettlementDto> StatusAsync(int id, CancellationToken ct)
    {
        var booking = await VisibleAsync(id,ct);
        var p = await db.Payments.Where(p => p.BookingId == id).OrderByDescending(p => p.Id)
            .FirstOrDefaultAsync(ct) ?? throw new NotFoundException();
        var r = await db.Refunds.SingleOrDefaultAsync(x => x.PaymentId == p.Id,ct);
        return new(id,booking.StatusId,p.StatusId,p.Amount,SandboxGateway.Currency,p.TransactionId,r?.StatusId,r?.ProviderRefundId);
    }

    public async Task<SettlementDto> ProcessRefundAsync(int bookingId, bool cash, CancellationToken ct)
    {
        var b = await VisibleAsync(bookingId,ct);
        if (cash != (b.MethodId == PaymentMethods.Cash)) throw new ConflictException("Pogrešan način povrata.");
        var refundId = await (from r in db.Refunds join p in db.Payments on r.PaymentId equals p.Id
            where p.BookingId == bookingId select (int?)r.Id).SingleOrDefaultAsync(ct) ?? throw new NotFoundException();
        await SettleRefundAsync(refundId, actor.Id, ct);
        return await StatusAsync(bookingId,ct);
    }

    internal async Task SettleRefundAsync(int id, int? adminId, CancellationToken ct)
    {
        var r = await db.Refunds.SingleAsync(x => x.Id == id,ct);
        if (r.StatusId == RefundStates.Refunded) return;
        if (adminId == null && (!r.IsAutomatic || r.NextCheckUtc == null || r.NextCheckUtc > Now)) return;
        var p = await db.Payments.SingleAsync(x => x.Id == r.PaymentId,ct);
        var b = await db.Bookings.SingleAsync(x => x.Id == p.BookingId,ct);
        if (p.StatusId != PaymentStates.Paid || b.StatusId != BookingStates.Cancelled || r.Amount != p.Amount)
            throw new ConflictException("Povrat zahtijeva otkazanu rezervaciju i punu evidentiranu uplatu.");
        var status = "COMPLETED";
        if (b.MethodId == PaymentMethods.PayPal)
        {
            CheckDemo(p);
            if (p.TransactionId == null) throw new ConflictException("Nedostaje identifikator naplate.");
            gateway.RequireSetup();
            if (adminId != null && r.StatusId == RefundStates.Failed)
            {
                r.RequestKey = Guid.NewGuid();
                r.ProviderRefundId = null;
                r.StatusId = RefundStates.Pending;
            }
            r.NextCheckUtc = Now.AddMinutes(5);
            await db.SaveChangesAsync(ct);
            var refund = await gateway.RefundAsync(p.TransactionId,r.RequestKey,r.ProviderRefundId,r.Amount,ct);
            r.ProviderRefundId = refund.Id;
            status = refund.Status;
        }
        else if (adminId == null || b.MethodId != PaymentMethods.Cash)
            throw new ConflictException("Gotovinski povrat evidentira administrator.");

        r.NextCheckUtc = null;
        if (status == "COMPLETED")
        {
            r.StatusId = RefundStates.Refunded;
            r.RefundedUtc = Now;
            db.Record(b,b.StatusId,adminId,Now,"RefundCompleted","Povrat je izvršen.");
        }
        else if (status is "FAILED" or "CANCELLED")
        {
            r.StatusId = RefundStates.Failed;
            db.Record(b,b.StatusId,adminId,Now,"RefundFailed","Povrat nije uspio. Potrebna je provjera.");
        }
        else r.NextCheckUtc = Now.AddMinutes(2);
        await db.SaveChangesAsync(ct);
    }
}
