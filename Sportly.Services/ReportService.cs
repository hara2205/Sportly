using Microsoft.EntityFrameworkCore;
using Sportly.Common.Services;
using Sportly.Model;
using Sportly.Services.Database;

namespace Sportly.Services;

internal record Turnover(string Court, int Method, decimal Paid, decimal Returned);
internal record Movement(string Court, int Method, int BookingId, DateTime At, decimal Returned, string Detail);
internal record Capacity(string Sport, int Hour, int Offered, int Occupied)
{
    public decimal? Percent => Rate(Occupied, Offered);
    public static decimal? Rate(int used, int all) => all == 0 ? null : Math.Round(100m * used / all, 2);
}

public sealed class ReportService(SportlyContext db)
{
    private sealed record Period(DateTime Start, DateTime End, int? CenterId, string Caption);

    private async Task<Period> Resolve(ReportSearch search, CancellationToken ct)
    {
        var center = search.CenterId is int id
            ? await db.Centers.Where(x => x.Id == id).Select(x => x.Name).SingleOrDefaultAsync(ct)
                ?? throw new NotFoundException()
            : "Svi sportski centri";
        var from = search.From!.Value;
        var through = search.Through!.Value;
        return new(SarajevoClock.ToUtc(from, 0), SarajevoClock.ToUtc(through.AddDays(1), 0),
            search.CenterId, $"{from:dd.MM.yyyy.} – {through:dd.MM.yyyy.}   /   {center}");
    }

    private IQueryable<Court> Courts(Period p) =>
        db.Courts.Where(c => p.CenterId == null || c.CenterId == p.CenterId);

    private IQueryable<Booking> Bookings(Period p) =>
        from b in db.Bookings
        join t in db.TimeSlots on b.TimeSlotId equals t.Id
        join c in Courts(p) on t.CourtId equals c.Id
        select b;

    private IQueryable<Payment> Payments(Period p) =>
        from payment in db.Payments
        join b in Bookings(p) on payment.BookingId equals b.Id
        where payment.StatusId == PaymentStates.Paid && payment.PaidUtc >= p.Start && payment.PaidUtc < p.End
        select payment;

    private IQueryable<Refund> Returns(Period p) =>
        from r in db.Refunds
        join payment in db.Payments on r.PaymentId equals payment.Id
        join b in Bookings(p) on payment.BookingId equals b.Id
        where r.StatusId == RefundStates.Refunded && r.RefundedUtc >= p.Start && r.RefundedUtc < p.End
        select r;

    private IQueryable<TimeSlot> Slots(Period p) =>
        from t in db.TimeSlots
        join c in Courts(p) on t.CourtId equals c.Id
        where t.Enabled && t.StartUtc >= p.Start && t.StartUtc < p.End
        select t;

    private sealed class SlotUsage
    {
        public int CourtId { get; init; }
        public DateTime StartUtc { get; init; }
        public int Occupied { get; init; }
    }

    private IQueryable<SlotUsage> Usage(Period p) =>
        from slot in Slots(p)
        join occupied in db.Bookings
            .Where(b => b.StatusId == BookingStates.Completed || b.StatusId == BookingStates.Confirmed)
            .Select(b => new { TimeSlotId = (int?)b.TimeSlotId }).Distinct()
            on (int?)slot.Id equals occupied.TimeSlotId into matches
        from match in matches.DefaultIfEmpty()
        select new SlotUsage
        {
            CourtId = slot.CourtId,
            StartUtc = slot.StartUtc,
            Occupied = match.TimeSlotId.HasValue ? 1 : 0
        };

    private IQueryable<Capacity> ByHour(Period p)
    {
        var slots = from slot in Usage(p)
                    join court in db.Courts on slot.CourtId equals court.Id
                    join sport in db.Sports on court.SportId equals sport.Id
                    select new { sport.Name, slot.StartUtc, slot.Occupied };
        // SQL Server uses the Windows time zone identifier for Sarajevo.
        var hours = db.Database.IsSqlServer()
            ? slots.Select(s => new { s.Name, s.Occupied,
                Hour = EF.Functions.AtTimeZone(EF.Functions.AtTimeZone(s.StartUtc, "UTC"), "Central European Standard Time").Hour })
            : slots.Select(s => new { s.Name, s.Occupied, Hour = Local(s.StartUtc).Hour });
        return hours.GroupBy(s => new { s.Name, s.Hour })
            .OrderBy(g => g.Key.Name).ThenBy(g => g.Key.Hour)
            .Select(g => new Capacity(g.Key.Name, g.Key.Hour, g.Count(), g.Sum(s => s.Occupied)));
    }

    public async Task<DashboardDto> DashboardAsync(ReportSearch search, CancellationToken ct)
    {
        var p = await Resolve(search, ct);
        var gross = await Payments(p).SumAsync(x => x.Amount, ct);
        var refunded = await Returns(p).SumAsync(x => x.Amount, ct);
        var count = await Bookings(p).CountAsync(b => b.CreatedUtc >= p.Start && b.CreatedUtc < p.End, ct);
        var usage = await Usage(p).GroupBy(s => 1)
            .Select(g => new { Offered = g.Count(), Occupied = g.Sum(s => s.Occupied) }).SingleOrDefaultAsync(ct);
        int offered = usage?.Offered ?? 0, occupied = usage?.Occupied ?? 0;
        var reviews = from r in db.Reviews
                      join b in Bookings(p) on r.BookingId equals b.Id
                      where b.StatusId == BookingStates.Completed && r.CreatedUtc >= p.Start && r.CreatedUtc < p.End
                      select (double?)r.Rating;
        var ratings = await reviews.GroupBy(x => 1)
            .Select(g => new { Average = g.Average(), Count = g.Count() }).SingleOrDefaultAsync(ct);
        return new(gross, refunded, gross - refunded, count, offered, occupied,
            Capacity.Rate(occupied, offered), ratings?.Average, ratings?.Count ?? 0);
    }

    public async Task<byte[]> CapacityAsync(ReportSearch search, CancellationToken ct)
    {
        var p = await Resolve(search, ct);
        var groups = await ByHour(p).ToListAsync(ct);
        return ReportPdf.CapacityReport(p.Caption, groups);
    }

    internal static DateTime Local(DateTime utc) => TimeZoneInfo.ConvertTimeFromUtc(utc, SarajevoClock.Zone);

    private IQueryable<Turnover> Totals(Period p)
    {
        var paid = Payments(p).Select(x => new { x.BookingId, Paid = x.Amount, Returned = 0m });
        var refunded = from r in Returns(p)
                       join payment in db.Payments on r.PaymentId equals payment.Id
                       select new { payment.BookingId, Paid = 0m, Returned = r.Amount };
        return from row in paid.Concat(refunded)
               join b in db.Bookings on row.BookingId equals b.Id
               join t in db.TimeSlots on b.TimeSlotId equals t.Id
               join c in db.Courts on t.CourtId equals c.Id
               join center in db.Centers on c.CenterId equals center.Id
               group row by new { c.Id, c.Name, Center = center.Name, b.MethodId } into g
               orderby g.Key.Center, g.Key.Name, g.Key.MethodId
               select new Turnover(g.Key.Center + " / " + g.Key.Name, g.Key.MethodId,
                   g.Sum(x => x.Paid), g.Sum(x => x.Returned));
    }

    public async Task<byte[]> FinanceAsync(ReportSearch search, CancellationToken ct)
    {
        var p = await Resolve(search, ct);
        var totals = await Totals(p).ToListAsync(ct);
        var details = from b in db.Bookings
                      join t in db.TimeSlots on b.TimeSlotId equals t.Id
                      join c in Courts(p) on t.CourtId equals c.Id
                      join center in db.Centers on c.CenterId equals center.Id
                      select new { b.Id, b.MethodId, Court = center.Name + " / " + c.Name };
        var rows = new List<Movement>();
        rows.AddRange(await (from r in Returns(p)
            join payment in db.Payments on r.PaymentId equals payment.Id
            join d in details on payment.BookingId equals d.Id
            select new Movement(d.Court, d.MethodId, d.Id, r.RefundedUtc!.Value,
                r.Amount, "Povrat #" + r.Id + " · " + r.Reason)).ToListAsync(ct));
        rows.AddRange(await (from e in db.BookingEvents
            join d in details on e.BookingId equals d.Id
            where e.ToStatusId == BookingStates.Cancelled && e.FromStatusId != BookingStates.Cancelled
                && e.AtUtc >= p.Start && e.AtUtc < p.End
            select new Movement(d.Court, d.MethodId, d.Id, e.AtUtc, 0,
                (e.IsRejection ? "Odbijeno · " : "Storno · ") + (e.Reason ?? e.Description))).ToListAsync(ct));
        return ReportPdf.Finance(p.Caption, totals, rows);
    }
}
