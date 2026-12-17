using System.Net.Http.Json;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Sportly.Model;
using Sportly.Services;
using Sportly.Services.Database;
using Xunit;
using static System.Net.HttpStatusCode;

namespace Sportly.Tests;

public sealed partial class ApiTests
{
    private const string BookingsUrl = "/api/Bookings";
    private ScheduleClock Clock => (ScheduleClock)app.Services.GetRequiredService<TimeProvider>();

    private async Task<int> PrepareSlot()
    {
        await VenueSeed();
        await Login("desktop","test");
        await Generate(Monday);
        await Login();
        return (await Slots(Monday))[0].Id;
    }

    private async Task<BookingDto> Reserve(int slot, int method = PaymentMethods.Cash)
    {
        var response = await client.PostAsJsonAsync(BookingsUrl, new { timeSlotId = slot, methodId = method });
        Assert.Equal(Created, response.StatusCode);
        return (await response.Content.ReadFromJsonAsync<BookingDto>())!;
    }

    [Fact]
    public async Task PriceAndOwnerAreServerControlled()
    {
        var slot = await PrepareSlot();
        Assert.Equal(BadRequest,(await client.PostAsJsonAsync(BookingsUrl,new { timeSlotId = slot, quotedAmount = 1, userId = 1 })).StatusCode);
        var b = await Reserve(slot);
        Assert.Equal(15m, b.QuotedAmount);
        Assert.Equal(BookingStates.Pending, b.StatusId);
        Assert.Equal(Conflict,(await client.PostAsJsonAsync(BookingsUrl,new { timeSlotId = slot })).StatusCode);
        Assert.Equal(Forbidden,(await client.PostAsync($"{BookingsUrl}/{b.Id}/confirm",null)).StatusCode);
        Assert.Equal(Created,(await client.PostAsJsonAsync("/api/auth/register",new {
            username = "another", password = "Testing123!", email = "another@example.invalid",
            firstName = "Test", lastName = "Other" })).StatusCode);
        await Login("another","Testing123!");
        var path = $"{BookingsUrl}/{b.Id}";
        Assert.Equal(NotFound,(await client.GetAsync(path)).StatusCode);
        Assert.Equal(NotFound,(await client.GetAsync(path+"/history")).StatusCode);
        Assert.Equal(NotFound,(await client.PostAsJsonAsync(path+"/cancel",new {})).StatusCode);
        Assert.Empty((await client.GetFromJsonAsync<PageResult<BookingDto>>(BookingsUrl))!.Items);
    }

    [Fact]
    public async Task PaidCashBookingCompletesAndCanBeReviewedOnce()
    {
        var b = await Reserve(await PrepareSlot());
        var path = $"{BookingsUrl}/{b.Id}";
        Assert.Equal(Conflict,(await client.PostAsJsonAsync(path+"/review",new { rating = 4 })).StatusCode);
        await Login("desktop","test");
        Assert.Equal(OK,(await client.PostAsync(path+"/confirm",null)).StatusCode);
        Assert.Equal(Conflict,(await client.PostAsJsonAsync(path+"/reject",new { reason = "Test" })).StatusCode);
        Assert.Equal(OK,(await client.PostAsync(path+"/cash",null)).StatusCode);
        Assert.Equal(Conflict,(await client.PostAsync(path+"/cash",null)).StatusCode);
        Assert.Equal(Conflict,(await client.PostAsync(path+"/complete",null)).StatusCode);
        Clock.Now = new DateTimeOffset(b.EndUtc);
        Assert.Equal(OK,(await client.PostAsync(path+"/complete",null)).StatusCode);
        await Login();
        var review = new { rating = 5, body = "Uredan teren." };
        Assert.Equal(OK,(await client.PostAsJsonAsync(path+"/review",review)).StatusCode);
        Assert.Equal(Conflict,(await client.PostAsJsonAsync(path+"/review",review)).StatusCode);
        var page = await client.GetFromJsonAsync<PageResult<BookingDto>>(
            BookingsUrl+"?statusId=3&centerId=1&client=client&from=2027-01-11&through=2027-01-11&includeTotalCount=true");
        Assert.Equal(1,page!.TotalCount);
        Assert.True(Assert.Single(page.Items).HasReview);
        var summary = await client.GetFromJsonAsync<RatingSummary>(CourtReviews + "/summary");
        Assert.Equal(2, summary!.TotalCount);
        Assert.Equal(4.5, summary.AverageRating);
        Assert.Equal(new[] { 0, 0, 0, 1, 1 }, summary.Distribution.Select(x => x.Count));
        Assert.Equal(5,(await client.GetFromJsonAsync<PageResult<BookingEventDto>>(path+"/history"))!.Items.Count);
    }

    [Fact]
    public async Task ExpiredHoldCanBeRebookedBeforeNextSweep()
    {
        var slot = await PrepareSlot();
        var first = await Reserve(slot, PaymentMethods.PayPal);
        Assert.Equal(Clock.Now.UtcDateTime.AddMinutes(15), first.HoldUntilUtc);
        await Login("desktop","test");
        Assert.Equal(Conflict,(await client.PostAsync($"{BookingsUrl}/{first.Id}/confirm",null)).StatusCode);
        await Login();
        Clock.Now = Clock.Now.AddMinutes(15);
        var next = await Reserve(slot, PaymentMethods.PayPal);
        Assert.NotEqual(first.Id,next.Id);
        Assert.Equal(BookingStates.Cancelled,(await client.GetFromJsonAsync<BookingDto>($"{BookingsUrl}/{first.Id}"))!.StatusId);
        Clock.Now = Clock.Now.AddMinutes(15);
        using var scope = app.Services.CreateScope();
        var expiry = scope.ServiceProvider.GetRequiredService<BookingExpiry>();
        Assert.Equal(1, await expiry.RunAsync(default));
        Assert.Equal(0, await expiry.RunAsync(default));
        Assert.Equal("Available",(await Slots(Monday))[0].Status);
    }

    [Theory]
    [InlineData(86400,true)]
    [InlineData(86399,false)]
    public async Task CancellationCutoffAndRefund(int seconds, bool allowed)
    {
        var b = await Reserve(await PrepareSlot());
        var path = $"{BookingsUrl}/{b.Id}";
        await Login("desktop","test");
        Assert.Equal(OK,(await client.PostAsync(path+"/confirm",null)).StatusCode);
        Assert.Equal(OK,(await client.PostAsync(path+"/cash",null)).StatusCode);
        await Login();
        Clock.Now = new DateTimeOffset(b.StartUtc.AddSeconds(-seconds));
        var response = await client.PostAsJsonAsync(path+"/cancel",new {});
        Assert.Equal(allowed ? OK : Conflict,response.StatusCode);
        using var scope = app.Services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<SportlyContext>();
        Assert.Equal(allowed ? 1 : 0, await db.Refunds.CountAsync());
        if (allowed)
        {
            var refund = await db.Refunds.SingleAsync();
            Assert.Equal(RefundStates.Pending, refund.StatusId);
            Assert.Equal(15m, refund.Amount);
            Assert.False(refund.IsAutomatic);
            Assert.Equal(Conflict,(await client.PostAsJsonAsync(path+"/cancel",new {})).StatusCode);
            await Reserve(b.TimeSlotId);
        }
    }

    [Fact]
    public async Task RejectionRequiresReasonAndQueuesMessage()
    {
        var b = await Reserve(await PrepareSlot());
        var path = $"{BookingsUrl}/{b.Id}/reject";
        await Login("desktop","test");
        Assert.Equal(BadRequest,(await client.PostAsJsonAsync(path,new { reason = "  " })).StatusCode);
        Assert.Equal(OK,(await client.PostAsJsonAsync(path,new { reason = "Popravka" })).StatusCode);
        using var scope = app.Services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<SportlyContext>();
        var e = await db.BookingEvents.SingleAsync(x => x.IsRejection);
        Assert.Equal(1,e.ActorId);
        Assert.Equal("Popravka",e.Reason);
        Assert.Equal(2,await db.Notifications.CountAsync());
        Assert.Contains("Popravka",(await db.OutboxMessages.SingleAsync(x => x.EventType == "BookingReject")).Payload);
    }

    [Fact]
    public async Task ConcurrentTimeOnAnotherCourtIsNotAllowed()
    {
        var slot = await PrepareSlot();
        var first = await Reserve(slot);
        using var scope = app.Services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<SportlyContext>();
        db.Add(new Court { Id = 2, CenterId = 1, SportId = 1, Active = true, Name = "Tenis B", Description = "Parket" });
        db.Add(new Rate { Id = 2, CourtId = 2, ValidFrom = Monday, HourlyPrice = 25, IsoDay = 1, StartMinute = 600, EndMinute = 720 });
        var other = new TimeSlot { CourtId = 2, RateId = 2, Enabled = true, StartUtc = first.StartUtc };
        db.Add(other);
        await db.SaveChangesAsync();
        var response = await client.PostAsJsonAsync(BookingsUrl, new { timeSlotId = other.Id });
        Assert.Equal(Conflict, response.StatusCode);
    }

    [Fact]
    public async Task RefundUsesVerifiedPaymentNotCatalogQuote()
    {
        var booking = await Reserve(await PrepareSlot(), PaymentMethods.PayPal);
        using var scope = app.Services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<SportlyContext>();
        var row = await db.Bookings.SingleAsync(x => x.Id == booking.Id);
        row.StatusId = BookingStates.Confirmed;
        db.Add(new Payment { BookingId = row.Id, Amount = 13.75m, CreatedUtc = row.CreatedUtc,
            PaidUtc = row.CreatedUtc, TransactionId = "TEST-CAPTURE", StatusId = PaymentStates.Paid });
        await db.SaveChangesAsync();
        var response = await client.PostAsJsonAsync($"{BookingsUrl}/{row.Id}/cancel", new {});
        Assert.Equal(OK, response.StatusCode);
        var refund = await db.Refunds.SingleAsync();
        Assert.Equal(13.75m, refund.Amount);
        Assert.Null(refund.RefundedUtc);
        Assert.True(refund.IsAutomatic);
        Assert.Equal(RefundStates.Pending, refund.StatusId);
    }
}
