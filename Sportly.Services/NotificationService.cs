using Microsoft.EntityFrameworkCore;
using Sportly.Model;
using Sportly.Services.Catalog;
using Sportly.Services.Database;

namespace Sportly.Services;

public sealed class NotificationService(SportlyContext db, ICurrentUser actor, TimeProvider clock)
{
    private IQueryable<Notification> Mine => db.Notifications.Where(n => n.UserId == actor.Id);

    public async Task<PageResult<NotificationDto>> ListAsync(NotificationSearch search, CancellationToken ct)
    {
        var q = Mine.AsNoTracking();
        if (search.Read.HasValue) q = q.Where(n => n.ReadUtc.HasValue == search.Read.Value);
        if (!string.IsNullOrWhiteSpace(search.Query))
            q = q.Where(n => n.Title.Contains(search.Query) || n.Body.Contains(search.Query));
        var page = await q.OrderByDescending(n => n.CreatedUtc).ThenByDescending(n => n.Id)
            .Select(n => new NotificationDto(n.Id,n.BookingId,n.Title,n.Body,n.CreatedUtc,n.ReadUtc))
            .PageAsync(search,ct);
        return page with { Items = page.Items.Select(n => n with {
            CreatedUtc = DateTime.SpecifyKind(n.CreatedUtc,DateTimeKind.Utc),
            ReadUtc = n.ReadUtc is DateTime t ? DateTime.SpecifyKind(t,DateTimeKind.Utc) : null
        }).ToArray() };
    }

    public Task<int> CountAsync(CancellationToken ct) => Mine.CountAsync(n => n.ReadUtc == null,ct);

    public async Task ReadAsync(int id, CancellationToken ct)
    {
        var item = await Mine.SingleOrDefaultAsync(n => n.Id == id,ct) ?? throw new NotFoundException();
        if (item.ReadUtc.HasValue) return;
        item.ReadUtc = clock.GetUtcNow().UtcDateTime;
        await db.SaveChangesAsync(ct);
    }
}

public sealed class BookingReminders(SportlyContext db, TimeProvider clock)
{
    public async Task<int> RunAsync(CancellationToken ct)
    {
        var now = clock.GetUtcNow().UtcDateTime;
        var end = now.AddHours(1);
        await using var tx = await db.BeginCatalogAsync(ct);
        var rows = await (from b in db.Bookings join s in db.TimeSlots on b.TimeSlotId equals s.Id
            join court in db.Courts on s.CourtId equals court.Id
            where b.StatusId == BookingStates.Confirmed && s.StartUtc > now && s.StartUtc <= end &&
                !db.OutboxMessages.Any(m => m.BookingId == b.Id && m.EventType == "BookingReminder")
            orderby s.StartUtc,b.Id select new { b.Id,b.UserId,s.StartUtc,court.Name }).Take(100).ToListAsync(ct);
        foreach (var row in rows)
        {
            var local = TimeZoneInfo.ConvertTimeFromUtc(row.StartUtc,Common.Services.SarajevoClock.Zone);
            var key = Guid.NewGuid();
            db.Notifications.Add(new Notification { MessageKey = key, BookingId = row.Id, UserId = row.UserId,
                Title = $"Podsjetnik za rezervaciju #{row.Id}", CreatedUtc = now,
                Body = $"{row.Name} · Termin počinje u {local:HH:mm} po lokalnom vremenu." });
            db.OutboxMessages.Add(new OutboxMessage { MessageKey = key, BookingId = row.Id,
                EventType = "BookingReminder", CreatedUtc = now, AvailableUtc = now,
                Payload = System.Text.Json.JsonSerializer.Serialize(new { row.Id,row.UserId,row.StartUtc }) });
        }
        if (rows.Count > 0) await db.SaveChangesAsync(ct);
        if (tx != null) await tx.CommitAsync(ct);
        return rows.Count;
    }
}
