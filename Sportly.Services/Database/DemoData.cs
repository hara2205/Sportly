using Microsoft.EntityFrameworkCore;
using Sportly.Common.Services;
using static Sportly.Model.BookingStates;

namespace Sportly.Services.Database;

public static class DemoData
{
    public static async Task PopulateEmptyAsync(SportlyContext db, DateTime now)
    {
        if (await db.Users.AnyAsync() || await db.Centers.AnyAsync() || await db.Cities.AnyAsync())
            return;

        var today = DateOnly.FromDateTime(TimeZoneInfo.ConvertTimeFromUtc(now, SarajevoClock.Zone));
        var adminRole = new Role { Name = "Admin" };
        var clientRole = new Role { Name = "Client" };
        var cities = new[] { "Mostar", "Sarajevo", "Tuzla" }.Select(n => new City { Name = n }).ToArray();
        var sports = new[] { "Fudbal", "Tenis", "Košarka", "Padel" }.Select(n => new Sport { Name = n }).ToArray();
        var amenities = new[] { "Parking", "Svlačionice", "Osvjetljenje" }.Select(n => new Amenity { Name = n }).ToArray();
        db.AddRange(adminRole, clientRole);
        db.AddRange(cities);
        db.AddRange(sports);
        db.AddRange(amenities);
        await db.SaveChangesAsync();

        User Account(string login, string name, Role role) => new()
        {
            Username = login, Email = login + "@example.invalid", FirstName = name, LastName = "Demo",
            RoleId = role.Id, Active = true, PasswordHash = BCrypt.Net.BCrypt.HashPassword("test"),
            MinPrice = 10, MaxPrice = 35
        };
        var admin = Account("desktop", "Hara", adminRole);
        User[] clients = [Account("mobile", "Ema", clientRole), Account("amar", "Amar", clientRole),
            Account("sara", "Sara", clientRole)];
        db.Add(admin);
        db.AddRange(clients);
        var centers = cities.Select((c,i) => new Center { Name = "Arena " + c.Name, CityId = c.Id,
            Address = $"Sportska {i+1}", Active = true }).ToArray();
        db.AddRange(centers);
        await db.SaveChangesAsync();
        for (int i = 0; i < clients.Length; i++)
        {
            db.Add(new FavoriteSport { UserId = clients[i].Id, SportId = sports[i].Id });
            for (int j = 0; j < 6; j++)
                db.Add(new SearchEntry { UserId = clients[i].Id, CityId = cities[j%3].Id,
                    SportId = sports[(i+j%2)%4].Id, MaxPrice = 25+j, MinRating = 3, CreatedUtc = now.AddDays(-j-1) });
        }

        var courts = centers.SelectMany(c => sports.Select(s => new Court { Name = $"{c.Name} · {s.Name}",
            Description = $"Teren za {s.Name.ToLowerInvariant()} u centru {c.Name}.",
            CenterId = c.Id, SportId = s.Id, Active = true })).ToArray();
        db.AddRange(courts);
        await db.SaveChangesAsync();
        for (int i = 0; i < courts.Length; i++)
        {
            var court = courts[i];
            foreach (var a in amenities.Take(2+i%2))
                db.Add(new CourtAmenity { CourtId = court.Id, AmenityId = a.Id });
            for (int p = 0; p < 2; p++)
            {
                var path = $"/demo/court-{i%4}-{p}.svg";
                db.Add(new CourtPhoto { CourtId = court.Id, Path = path, ThumbnailPath = path, IsPrimary = p == 0 });
            }
            for (int day = 1; day <= 7; day++)
            {
                db.Add(new OpeningHours { CourtId = court.Id, IsoDay = day, StartMinute = 480, EndMinute = 1320 });
                foreach (int start in new[] { 480, 1020 })
                    db.Add(new Rate { CourtId = court.Id, IsoDay = day, StartMinute = start,
                        EndMinute = start == 480 ? 1020 : 1320, ValidFrom = today.AddDays(-30),
                        HourlyPrice = 12 + i + (start == 480 ? 0 : 8) });
            }
        }
        await db.SaveChangesAsync();
        var rates = db.Rates.Local.ToDictionary(r => (r.CourtId, r.IsoDay, r.StartMinute));
        var samples = new List<(TimeSlot Slot, decimal Price, int CourtIndex, int Offset)>();
        for (int i = 0; i < courts.Length; i++)
        for (int offset = -14; offset <= 30; offset++)
        for (int hour = 8; hour < 22; hour++)
        {
            var day = today.AddDays(offset);
            int weekday = ((int)day.DayOfWeek+6)%7+1;
            var rate = rates[(courts[i].Id, weekday, hour < 17 ? 480 : 1020)];
            var slot = new TimeSlot { CourtId = courts[i].Id, RateId = rate.Id,
                StartUtc = SarajevoClock.ToUtc(day, hour), Enabled = hour != 8 || offset != 1 };
            db.Add(slot);
            if ((offset < 0 && hour == 18+i%3) || (offset >= 2 && offset <= 6 && hour == 17))
                samples.Add((slot, rate.HourlyPrice, i, offset));
        }
        await db.SaveChangesAsync();
        db.ChangeTracker.Clear();

        foreach (var (slot, price, index, offset) in samples)
        {
            var client = clients[(index+Math.Abs(offset))%3];
            int state = offset < 0 ? Completed : offset switch { 2 => Confirmed, 3 => Pending, _ => Cancelled };
            bool rejected = offset == 5, failed = offset == 6, refunded = offset == 4;
            bool cash = rejected || (offset < 0 && index%2 == 1);
            var created = offset < 0 ? slot.StartUtc.AddDays(-2) : state == Pending ? now : now.AddHours(-3);
            var booking = new Booking { TimeSlotId = slot.Id, UserId = client.Id, MethodId = cash ? 2 : 1,
                StatusId = state, CreatedUtc = created, QuotedAmount = price,
                HoldUntilUtc = cash ? null : created.AddMinutes(15) };
            db.Add(booking);
            await db.SaveChangesAsync();
            void Record(int? from, int to, int? actor, DateTime at, string text)
            {
                db.Add(new BookingEvent { BookingId = booking.Id, FromStatusId = from, ToStatusId = to,
                    ActorId = actor, AtUtc = at, Description = text, IsRejection = rejected && to == Cancelled,
                    Reason = to == Cancelled ? text : null });
            }
            Record(null, Pending, client.Id, created, "Zahtjev zaprimljen");
            if (state == Confirmed || state == Completed || refunded)
                Record(Pending, Confirmed, cash ? admin.Id : null, created.AddMinutes(2), "Rezervacija potvrđena");
            if (state == Completed)
            {
                Record(Confirmed, Completed, null, slot.StartUtc.AddHours(1), "Termin završen");
                // Leave the latest completed bookings available for the mobile review demo.
                if (offset < -1)
                    db.Add(new Review { BookingId = booking.Id, Rating = 3+(index-offset)%3,
                        Body = "Termin je održan prema rasporedu.", CreatedUtc = slot.StartUtc.AddHours(2) });
            }
            if (state == Cancelled)
                Record(refunded ? Confirmed : Pending, Cancelled, rejected ? admin.Id : refunded ? client.Id : null,
                    created.AddMinutes(20), rejected ? "Vanredno održavanje terena" :
                    refunded ? "Klijent otkazao termin" : "Isteklo vrijeme za uplatu");
            if (!rejected)
            {
                bool paid = !failed && state != Pending;
                var payment = new Payment { BookingId = booking.Id, Amount = price, CreatedUtc = created,
                    StatusId = failed ? 3 : paid ? 2 : 1, OrderId = cash ? null : $"DEMO-ORDER-{booking.Id}",
                    PaidUtc = paid ? cash ? slot.StartUtc : created.AddMinutes(2) : null,
                    TransactionId = paid && !cash ? $"DEMO-CAPTURE-{booking.Id}" : null,
                    RecordedById = cash ? admin.Id : null };
                db.Add(payment);
                if (refunded)
                {
                    await db.SaveChangesAsync();
                    db.Add(new Refund { PaymentId = payment.Id, Amount = payment.Amount, StatusId = 2,
                        RequestedById = client.Id, IsAutomatic = true, RequestKey = Guid.NewGuid(),
                        ProviderRefundId = $"DEMO-REFUND-{booking.Id}", RequestedUtc = created.AddMinutes(20),
                        RefundedUtc = created.AddMinutes(22), Reason = "Otkazivanje na zahtjev klijenta" });
                }
            }
            db.Add(new Notification { BookingId = booking.Id, UserId = client.Id, Title = courts[index].Name,
                Body = refunded ? "Povrat novca izvršen." : rejected ? "Odbijeno zbog održavanja." :
                failed ? "Plaćanje nije uspjelo." : state == Pending ? "Čeka se uplata." :
                state == Completed ? "Termin završen." : "Rezervacija potvrđena.",
                CreatedUtc = state == Completed ? slot.StartUtc.AddHours(1) : now,
                ReadUtc = state == Completed ? now : null, MessageKey = Guid.NewGuid() });
            await db.SaveChangesAsync();
            db.ChangeTracker.Clear();
        }
    }
}
