using Microsoft.EntityFrameworkCore;
using Sportly.Services.Database;
using Sportly.Model;

namespace Sportly.Services.Catalog;

internal static class VenueRules
{
    public static IQueryable<Court> VisibleCourts(this SportlyContext db, bool admin) =>
        admin ? db.Courts : db.Courts.Where(c => c.Active && db.Centers.Any(s => s.Id == c.CenterId && s.Active));

    public static async Task RequireCourtAsync(this SportlyContext db, int id, bool admin, CancellationToken ct)
    {
        if (!await db.VisibleCourts(admin).AnyAsync(c => c.Id == id, ct)) throw new NotFoundException();
    }

    public static IQueryable<Booking> Occupied(this SportlyContext db, DateTime now) =>
        db.Bookings.Where(b => b.StatusId == BookingStates.Confirmed || b.StatusId == BookingStates.Completed ||
            (b.StatusId == BookingStates.Pending && (b.HoldUntilUtc == null || b.HoldUntilUtc > now)));

    public static async Task CheckClosureAsync(this SportlyContext db, IQueryable<Court> courts, CancellationToken ct)
    {
        var now = DateTime.UtcNow;
        var slots = db.TimeSlots.Where(s => s.StartUtc > now.AddHours(-1) && courts.Any(c => c.Id == s.CourtId));
        if (await db.Occupied(now).AnyAsync(b => slots.Any(s => s.Id == b.TimeSlotId), ct))
            throw new ConflictException("Prvo riješite rezervacije u toku i predstojeće rezervacije.");
    }

    public static async Task<PageResult<T>> PageAsync<T>(this IQueryable<T> query, BaseSearchObject page,
        CancellationToken ct)
    {
        int? count = page.IncludeTotalCount ? await query.CountAsync(ct) : null;
        var items = await query.Skip((page.Page-1)*page.PageSize).Take(page.PageSize).ToListAsync(ct);
        return new(items, page.Page, page.PageSize, count);
    }
}
