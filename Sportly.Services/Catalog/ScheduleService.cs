using Microsoft.EntityFrameworkCore;
using Sportly.Common.Services;
using Sportly.Model;
using Sportly.Services.Database;

namespace Sportly.Services.Catalog;

public sealed class ScheduleService(SportlyContext db, ICurrentUser actor, TimeProvider clock)
{
    private DateTime Now => clock.GetUtcNow().UtcDateTime;
    private static DateOnly LocalDay(DateTime utc) =>
        DateOnly.FromDateTime(TimeZoneInfo.ConvertTimeFromUtc(utc, SarajevoClock.Zone));
    private static int Iso(DateOnly day) => ((int)day.DayOfWeek + 6) % 7 + 1;
    private static DateTime Midnight(DateOnly day) => SarajevoClock.ToUtc(day, 0);

    public async Task<PageResult<HoursDto>> HoursAsync(int courtId, ScheduleSearch page, CancellationToken ct)
    {
        await db.RequireCourtAsync(courtId, actor.IsAdmin, ct);
        return await db.OpeningHours.Where(h => h.CourtId == courtId && (!page.IsoDay.HasValue || h.IsoDay == page.IsoDay))
            .OrderBy(h => h.IsoDay).ThenBy(h => h.StartMinute)
            .Select(h => new HoursDto(h.IsoDay, h.StartMinute / 60, h.EndMinute / 60)).PageAsync(page, ct);
    }

    public async Task<PageResult<RateDto>> PricesAsync(int courtId, ScheduleSearch page, CancellationToken ct)
    {
        await db.RequireCourtAsync(courtId, actor.IsAdmin, ct);
        var date = page.On ?? LocalDay(Now);
        return await db.Rates.Where(r => r.CourtId == courtId && (!page.IsoDay.HasValue || r.IsoDay == page.IsoDay)
            && r.ValidFrom <= date && (r.ValidUntil == null || r.ValidUntil > date))
            .OrderBy(r => r.IsoDay).ThenBy(r => r.StartMinute)
            .Select(r => new RateDto(r.Id, r.IsoDay, r.StartMinute / 60, r.EndMinute / 60, r.HourlyPrice,
                r.ValidFrom, r.ValidUntil)).PageAsync(page, ct);
    }

    private static List<(int Start, int End)> Validate(HourBand[] bands)
    {
        var hours = new List<(int Start, int End)>();
        foreach (var b in bands)
        {
            if (b.FromHour >= b.ToHour || decimal.Round(b.HourlyPrice, 2) != b.HourlyPrice)
                throw new BusinessException("Kraj mora biti poslije početka, a cijena ima najviše dvije decimale.");
            if (hours.Count > 0 && hours[^1].End > b.FromHour)
                throw new BusinessException("Satnice se ne smiju preklapati.");
            if (hours.Count > 0 && hours[^1].End == b.FromHour)
                hours[^1] = (hours[^1].Start, b.ToHour);
            else hours.Add((b.FromHour, b.ToHour));
        }
        return hours;
    }

    public async Task<PlanResult> SetDayAsync(int courtId, int day, DayPlan plan, CancellationToken ct)
    {
        if (plan.Bands.Any(b => b is null)) throw new BusinessException("Nedostaje satnica.");
        var bands = plan.Bands.OrderBy(b => b.FromHour).ToArray();
        var hours = Validate(bands);
        await using var tx = await db.BeginCatalogAsync(ct);
        await db.RequireCourtAsync(courtId, true, ct);
        var now = Now;
        var today = LocalDay(now);
        var rates = await db.Rates.Where(r => r.CourtId == courtId && r.IsoDay == day && r.ValidUntil == null)
            .OrderBy(r => r.StartMinute).ToListAsync(ct);
        var effective = rates.Count == 0 && !await db.Rates.AnyAsync(r => r.CourtId == courtId &&
            r.IsoDay == day && r.ValidUntil > today, ct) ? today : today.AddDays(1);
        if (rates.Select(r => (r.StartMinute, r.EndMinute, r.HourlyPrice))
            .SequenceEqual(bands.Select(b => (60*b.FromHour,60*b.ToHour,b.HourlyPrice))))
            return new(rates.FirstOrDefault()?.ValidFrom ?? effective, bands.Length, 0);

        var cutoff = Midnight(effective);
        var future = from s in db.TimeSlots join r in db.Rates on s.RateId equals r.Id
                     where s.CourtId == courtId && s.StartUtc >= cutoff && r.IsoDay == day select s;
        var slots = await future.ToListAsync(ct);
        var occupied = (await (from b in db.Occupied(now) join s in future on b.TimeSlotId equals s.Id
            select s.Id).ToListAsync(ct)).ToHashSet();
        var replacements = new List<Rate>();
        foreach (var b in bands)
        {
            var rate = rates.FirstOrDefault(r => r.ValidFrom == effective && r.StartMinute == b.FromHour * 60);
            if (rate == null)
            {
                rate = new Rate { CourtId = courtId, IsoDay = day, StartMinute = b.FromHour * 60, ValidFrom = effective };
                db.Add(rate);
            }
            rate.EndMinute = b.ToHour * 60;
            rate.HourlyPrice = b.HourlyPrice;
            replacements.Add(rate);
        }
        foreach (var old in rates.Where(r => r.ValidFrom < effective)) old.ValidUntil = effective;
        var obsolete = rates.Where(r => r.ValidFrom == effective && !replacements.Contains(r)).ToList();
        var assignments = slots.Select(slot =>
        {
            int minute = TimeZoneInfo.ConvertTimeFromUtc(slot.StartUtc, SarajevoClock.Zone).Hour * 60;
            return (Slot: slot, Rate: replacements.SingleOrDefault(r => r.StartMinute <= minute && minute < r.EndMinute));
        }).ToList();
        if (assignments.Any(a => a.Rate == null && occupied.Contains(a.Slot.Id)))
            throw new ConflictException("Novi raspored bi zatvorio rezervisani termin.");
        var unused = assignments.Where(a => a.Rate == null && obsolete.Any(r => r.Id == a.Slot.RateId))
            .Select(a => a.Slot.Id).ToHashSet();
        if (unused.Count > 0 && await db.Bookings.AnyAsync(b => unused.Contains(b.TimeSlotId), ct))
            throw new ConflictException("Verzija cijene ima historiju rezervacija. Odaberite drugi period izmjene.");

        var previous = await db.OpeningHours.Where(x => x.CourtId == courtId && x.IsoDay == day).ToListAsync(ct);
        db.RemoveRange(previous);
        await db.SaveChangesAsync(ct);
        foreach (var interval in hours)
            db.Add(new OpeningHours { CourtId = courtId, IsoDay = day,
                StartMinute = interval.Start * 60, EndMinute = interval.End * 60 });
        int disabled = 0;
        foreach (var (slot,rate) in assignments)
        {
            if (rate != null) slot.RateId = rate.Id;
            else if (unused.Contains(slot.Id)) { db.Remove(slot); disabled++; }
            else if (slot.Enabled) { slot.Enabled = false; disabled++; }
        }
        await db.SaveChangesAsync(ct);
        if (obsolete.Count > 0)
        {
            db.RemoveRange(obsolete);
            await db.SaveChangesAsync(ct);
        }
        if (tx != null) await tx.CommitAsync(ct);
        return new(effective, bands.Length, disabled);
    }

    public async Task<GenerationResult> GenerateAsync(int courtId, GenerateSlots range, CancellationToken ct)
    {
        var now = Now;
        var today = LocalDay(now);
        if (range.From < today || range.Through < range.From || range.Through > today.AddYears(1) ||
            range.Through.DayNumber - range.From.DayNumber >= 90)
            throw new BusinessException("Odaberite 1 do 90 dana unutar naredne godine.");
        await using var tx = await db.BeginCatalogAsync(ct);
        await db.RequireCourtAsync(courtId, true, ct);
        var from = Midnight(range.From);
        var end = Midnight(range.Through.AddDays(1));
        var existing = (await db.TimeSlots.Where(s => s.CourtId == courtId && s.StartUtc >= from && s.StartUtc < end)
            .Select(s => s.StartUtc).ToListAsync(ct)).ToHashSet();
        var rates = await db.Rates.Where(r => r.CourtId == courtId && r.ValidFrom <= range.Through &&
            (r.ValidUntil == null || r.ValidUntil > range.From)).ToListAsync(ct);
        if (rates.Count == 0) throw new BusinessException("Prvo unesite radno vrijeme i cijene.");
        int created = 0, skipped = 0;
        // UTC iteration skips the spring gap and keeps both distinct autumn hours.
        for (var utc = from; utc < end; utc = utc.AddHours(1))
        {
            if (utc <= now) continue;
            var local = TimeZoneInfo.ConvertTimeFromUtc(utc, SarajevoClock.Zone);
            var day = DateOnly.FromDateTime(local);
            var minute = local.Hour * 60;
            var rate = rates.SingleOrDefault(r => r.IsoDay == Iso(day) && r.ValidFrom <= day &&
                (r.ValidUntil == null || day < r.ValidUntil) && r.StartMinute <= minute && minute < r.EndMinute);
            if (rate == null) continue;
            if (existing.Contains(utc)) { skipped++; continue; }
            db.Add(new TimeSlot { CourtId = courtId, RateId = rate.Id, StartUtc = utc, Enabled = true });
            created++;
        }
        await db.SaveChangesAsync(ct);
        if (tx != null) await tx.CommitAsync(ct);
        return new(created, skipped);
    }

    public async Task SetEnabledAsync(int courtId, int id, bool enabled, CancellationToken ct)
    {
        await using var tx = await db.BeginCatalogAsync(ct);
        var now = Now;
        var slot = await db.TimeSlots.SingleOrDefaultAsync(s => s.CourtId == courtId && s.Id == id, ct)
            ?? throw new NotFoundException();
        if (slot.StartUtc <= now || await db.Occupied(now).AnyAsync(b => b.TimeSlotId == slot.Id, ct))
            throw new ConflictException("Prošli i rezervisani termini su zaključani.");
        var day = LocalDay(slot.StartUtc);
        int minute = TimeZoneInfo.ConvertTimeFromUtc(slot.StartUtc, SarajevoClock.Zone).Hour * 60;
        if (enabled && !await db.Rates.AnyAsync(r => r.Id == slot.RateId && r.ValidFrom <= day &&
            r.StartMinute <= minute && minute < r.EndMinute &&
            (r.ValidUntil == null || r.ValidUntil > day), ct))
            throw new ConflictException("Termin je izvan važećeg rasporeda.");
        slot.Enabled = enabled;
        await db.SaveChangesAsync(ct);
        if (tx != null) await tx.CommitAsync(ct);
    }

    public async Task<PageResult<TimeSlotDto>> CalendarAsync(int courtId, CalendarSearch search, CancellationToken ct)
    {
        await db.RequireCourtAsync(courtId, actor.IsAdmin, ct);
        var day = search.Date!.Value;
        if (day.Year is < 1900 or > 9998) throw new BusinessException("Datum je izvan raspona.");
        var start = Midnight(day);
        var end = Midnight(day.AddDays(1));
        var now = Now;
        var occupied = db.Occupied(now);
        var active = await db.VisibleCourts(false).AnyAsync(c => c.Id == courtId, ct);
        var rows = await (from s in db.TimeSlots join r in db.Rates on s.RateId equals r.Id
                          where s.CourtId == courtId && s.StartUtc >= start && s.StartUtc < end
                          orderby s.StartUtc
                          select new { s.Id, s.StartUtc, s.Enabled, r.HourlyPrice,
                              Taken = occupied.Any(b => b.TimeSlotId == s.Id) }).PageAsync(search, ct);
        var items = rows.Items.Select(row =>
        {
            var utc = DateTime.SpecifyKind(row.StartUtc, DateTimeKind.Utc);
            var local = TimeZoneInfo.ConvertTime(new DateTimeOffset(utc), SarajevoClock.Zone);
            string status = !active || !row.Enabled || utc <= now ? "Disabled" : row.Taken ? "Occupied" : "Available";
            return new TimeSlotDto(row.Id, utc, utc.AddHours(1), local, row.HourlyPrice, row.Enabled, status);
        }).ToList();
        return new(items, rows.Page, rows.PageSize, rows.TotalCount);
    }
}
