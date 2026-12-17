using System.Net.Http.Json;
using Microsoft.Extensions.DependencyInjection;
using Sportly.Model;
using Sportly.Services.Database;
using Xunit;
using static System.Net.HttpStatusCode;

namespace Sportly.Tests;

public sealed partial class ApiTests
{
    private static readonly DateOnly Monday = new(2027,1,11);
    private const string Root = "/api/Courts/1/";
    private sealed class ScheduleClock : TimeProvider
    {
        public DateTimeOffset Now { get; set; } = new(2027,1,1,12,0,0,TimeSpan.Zero);
        public override DateTimeOffset GetUtcNow() => Now;
    }

    private Task<HttpResponseMessage> Plan(int day, params (int Start, int End, decimal Price)[] bands) =>
        client.PutAsJsonAsync(Root+"schedule/"+day, new { bands = bands.Select(b =>
            new { fromHour = b.Start, toHour = b.End, hourlyPrice = b.Price }) });

    [Fact]
    public async Task RatePaginationPreservesWeekdayAndPageSize()
    {
        await VenueSeed();
        await Login("desktop","test");
        Assert.Equal(OK,(await Plan(2,(8,10,20),(10,12,25))).StatusCode);
        var page = await client.GetFromJsonAsync<PageResult<RateDto>>(
            Root+"rates?isoDay=2&on=2027-01-12&page=2&pageSize=1&includeTotalCount=true");
        Assert.Equal(2, page!.TotalCount);
        Assert.Equal(2, page.Page);
        Assert.Equal(1, page.PageSize);
        Assert.Equal(25m, Assert.Single(page.Items).HourlyPrice);
    }

    private async Task<GenerationResult> Generate(DateOnly date)
    {
        var response = await client.PostAsJsonAsync(Root+"slots/generate",new { from = date, through = date });
        Assert.Equal(OK, response.StatusCode);
        return (await response.Content.ReadFromJsonAsync<GenerationResult>())!;
    }

    private async Task<IReadOnlyList<TimeSlotDto>> Slots(DateOnly date) =>
        (await client.GetFromJsonAsync<PageResult<TimeSlotDto>>(Root+$"slots?date={date:yyyy-MM-dd}&pageSize=100"))!.Items;

    [Fact]
    public async Task ScheduleValidatesAndGeneratesOnlyOnce()
    {
        await VenueSeed();
        await Login("desktop","test");
        Assert.Equal(BadRequest, (await Plan(1,(8,11,20),(10,12,30))).StatusCode);
        Assert.Equal(BadRequest, (await Plan(1,(8,10,1.001m))).StatusCode);
        Assert.Equal(OK, (await Plan(1,(8,10,20),(10,12,30),(15,16,40))).StatusCode);
        var hours = await client.GetFromJsonAsync<PageResult<HoursDto>>(Root+"hours?isoDay=1");
        Assert.Equal(2,hours!.Items.Count);
        Assert.Equal(5,(await Generate(Monday)).Created);
        Assert.Equal(new GenerationResult(0,5),await Generate(Monday));
        var slots = await Slots(Monday);
        Assert.All(slots, s => Assert.Equal("Available",s.Status));
        Assert.Equal(new decimal[] { 20,20,30,30,40 }, slots.Select(s => s.HourlyPrice));
        var path = Root+"slots/"+slots[0].Id;
        Assert.Equal(NoContent,(await client.PutAsJsonAsync(path,new { enabled = false })).StatusCode);
        await Generate(Monday);
        Assert.Equal("Disabled",(await Slots(Monday))[0].Status);
        Assert.Equal(OK,(await Plan(1,(8,12,25))).StatusCode);
        Assert.Equal(4,(await Slots(Monday)).Count);
        Assert.Equal(NoContent,(await client.PutAsJsonAsync(path,new { enabled = true })).StatusCode);
        await Login();
        Assert.Equal(Forbidden,(await Plan(1)).StatusCode);
        Assert.Equal("Disabled",Assert.Single(await Slots(new DateOnly(2025,1,6))).Status);
        Assert.Equal(BadRequest,(await client.GetAsync(Root+"slots")).StatusCode);
    }

    [Fact]
    public async Task OccupiedTimesAreProtected()
    {
        await VenueSeed();
        await Login("desktop","test");
        await Generate(Monday);
        var slots = await Slots(Monday);
        using var scope = app.Services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<SportlyContext>();
        db.Add(new Booking { TimeSlotId = slots[0].Id, MethodId = 2, UserId = 2,
            QuotedAmount = 15, StatusId = BookingStates.Confirmed });
        db.Add(new Booking { TimeSlotId = slots[1].Id, MethodId = 1, UserId = 2,
            QuotedAmount = 15, StatusId = BookingStates.Pending, HoldUntilUtc = new DateTime(2026,12,31) });
        await db.SaveChangesAsync();
        var states = await Slots(Monday);
        Assert.Equal("Occupied",states[0].Status);
        Assert.Equal("Available",states[1].Status);
        Assert.Equal(Conflict,(await Plan(1)).StatusCode);
        Assert.Equal(Conflict,(await client.PutAsJsonAsync(Root+"slots/"+slots[0].Id,new { enabled=false })).StatusCode);
        Assert.Equal(Conflict,(await client.DeleteAsync("/api/Centers/1")).StatusCode);
        Assert.Equal(Conflict,(await client.DeleteAsync("/api/Courts/1")).StatusCode);
    }

    [Fact]
    public async Task SarajevoCalendarHandlesBothClockChanges()
    {
        await VenueSeed();
        await Login("desktop","test");
        Assert.Equal(OK,(await Plan(7,(0,24,25))).StatusCode);
        var spring = new DateOnly(2027,3,28);
        var autumn = new DateOnly(2027,10,31);
        Assert.Equal(23,(await Generate(spring)).Created);
        Assert.Equal(25,(await Generate(autumn)).Created);
        Assert.DoesNotContain(await Slots(spring), s => s.LocalStart.Hour == 2);
        var repeated = (await Slots(autumn)).Where(s => s.LocalStart.Hour == 2).ToArray();
        Assert.Equal(2,repeated.Length);
        Assert.NotEqual(repeated[0].LocalStart.Offset,repeated[1].LocalStart.Offset);
    }
}
