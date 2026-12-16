using Microsoft.EntityFrameworkCore;
using Sportly.Common.Services;
using Sportly.Model;
using Sportly.Services.BookingStateMachine;
using Sportly.Services.Catalog;
using Sportly.Services.Database;

namespace Sportly.Services;

public sealed class BookingQueries(SportlyContext db, ICurrentUser actor, TimeProvider clock)
{
    internal IQueryable<Booking> Visible => actor.IsAdmin ? db.Bookings : db.Bookings.Where(b => b.UserId == actor.Id);

    private IQueryable<BookingDto> Rows() =>
        from b in Visible.AsNoTracking()
        join s in db.TimeSlots on b.TimeSlotId equals s.Id
        join c in db.Courts on s.CourtId equals c.Id
        join center in db.Centers on c.CenterId equals center.Id
        join user in db.Users on b.UserId equals user.Id
        select new BookingDto
        {
            Id = b.Id, TimeSlotId = s.Id, CourtId = c.Id, Court = c.Name, Center = center.Name,
            PrimaryPhotoId = db.CourtPhotos.Where(p => p.CourtId == c.Id && p.IsPrimary).Select(p => (int?)p.Id).FirstOrDefault(),
            Client = user.Username, StatusId = b.StatusId, MethodId = b.MethodId, QuotedAmount = b.QuotedAmount,
            CreatedUtc = b.CreatedUtc, StartUtc = s.StartUtc, HoldUntilUtc = b.HoldUntilUtc,
            IsPaid = db.Payments.Any(p => p.BookingId == b.Id && p.StatusId == PaymentStates.Paid),
            HasReview = db.Reviews.Any(r => r.BookingId == b.Id),
            RefundStatusId = (from p in db.Payments join r in db.Refunds on p.Id equals r.PaymentId
                              where p.BookingId == b.Id select (int?)r.StatusId).FirstOrDefault()
        };

    private BookingDto Describe(BookingDto b)
    {
        b.StartUtc = DateTime.SpecifyKind(b.StartUtc, DateTimeKind.Utc);
        b.CreatedUtc = DateTime.SpecifyKind(b.CreatedUtc, DateTimeKind.Utc);
        b.HoldUntilUtc = b.StatusId == BookingStates.Pending && b.HoldUntilUtc is DateTime deadline
            ? DateTime.SpecifyKind(deadline, DateTimeKind.Utc) : null;
        b.AllowedActions = BaseBookingState.GetBookingState(b.StatusId)
            .GetAllowedActions(b, actor.IsAdmin, clock.GetUtcNow().UtcDateTime).Select(a => a.ToString()).ToArray();
        return b;
    }

    public async Task<BookingDto> GetAsync(int id, CancellationToken ct) =>
        Describe(await Rows().SingleOrDefaultAsync(b => b.Id == id, ct) ?? throw new NotFoundException());

    public async Task<PageResult<BookingDto>> ListAsync(BookingSearch search, CancellationToken ct)
    {
        var q = Rows();
        if (search.From > search.Through || search.From?.Year is < 1900 or > 9998 ||
            search.Through?.Year is < 1900 or > 9998) throw new BusinessException("Neispravan period pretrage.");
        if (search.From is DateOnly from)
        {
            var start = SarajevoClock.ToUtc(from, 0);
            q = q.Where(b => b.StartUtc >= start);
        }
        if (search.Through is DateOnly through)
        {
            var end = SarajevoClock.ToUtc(through.AddDays(1), 0);
            q = q.Where(b => b.StartUtc < end);
        }
        if (search.StatusId.HasValue) q = q.Where(b => b.StatusId == search.StatusId);
        if (search.CourtId.HasValue) q = q.Where(b => b.CourtId == search.CourtId);
        if (search.CenterId.HasValue) q = q.Where(b => db.Courts.Any(c => c.Id == b.CourtId && c.CenterId == search.CenterId));
        if (!string.IsNullOrWhiteSpace(search.Client)) q = q.Where(b => b.Client.Contains(search.Client.Trim()));
        if (!string.IsNullOrWhiteSpace(search.Query))
        {
            var term = search.Query.Trim();
            q = q.Where(b => b.Court.Contains(term) || b.Center.Contains(term) || b.Client.Contains(term));
        }
        var page = await q.OrderByDescending(b => b.CreatedUtc).ThenByDescending(b => b.Id).PageAsync(search, ct);
        foreach (var item in page.Items) Describe(item);
        return page;
    }

    public async Task<PageResult<BookingEventDto>> HistoryAsync(int id, BaseSearchObject page, CancellationToken ct)
    {
        if (!await Visible.AnyAsync(b => b.Id == id, ct)) throw new NotFoundException();
        var events = from e in db.BookingEvents
                     join user in db.Users on e.ActorId equals user.Id into users
                     from user in users.DefaultIfEmpty()
                     where e.BookingId == id && (page.Query == null || e.Description.Contains(page.Query))
                     orderby e.AtUtc descending, e.Id descending
                     select new BookingEventDto(e.Id, e.FromStatusId, e.ToStatusId,
                        user == null ? null : user.Username, e.AtUtc, e.Description, e.IsRejection, e.Reason);
        var result = await events.PageAsync(page, ct);
        return result with { Items = result.Items.Select(e => e with { AtUtc = DateTime.SpecifyKind(e.AtUtc, DateTimeKind.Utc) }).ToArray() };
    }
}
