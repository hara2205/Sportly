using System.Net.Http.Json;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Sportly.Model;
using Sportly.Services.Database;
using Xunit;
using static System.Net.HttpStatusCode;

namespace Sportly.Tests;

public sealed partial class ApiTests
{
    private const string Reports = "/api/Reports/";
    private const string January = "?from=2025-01-01&through=2025-01-31";

    [Fact]
    public async Task ReportsRequireAdminAndValidDates()
    {
        await VenueSeed();
        Assert.Equal(Unauthorized, (await client.GetAsync(Reports + "dashboard" + January)).StatusCode);
        await Login();
        foreach (var path in new[] { "finance.pdf", "capacity.pdf", "dashboard" })
            Assert.Equal(Forbidden, (await client.GetAsync(Reports + path + January)).StatusCode);
        await Login("desktop", "test");
        Assert.Equal(BadRequest, (await client.GetAsync(Reports + "dashboard")).StatusCode);
        Assert.Equal(BadRequest, (await client.GetAsync(Reports + "finance.pdf?from=2025-02-01&through=2025-01-31")).StatusCode);
        Assert.Equal(NotFound, (await client.GetAsync(Reports + "dashboard" + January + "&centerId=999")).StatusCode);
    }

    [Fact]
    public async Task RefundBelongsToLocalMonthOfReturn()
    {
        await VenueSeed();
        await Login("desktop", "test");
        using var scope = app.Services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<SportlyContext>();
        var paid = new DateTime(2025, 1, 31, 22, 59, 0, DateTimeKind.Utc);
        (await db.Bookings.SingleAsync()).CreatedUtc = paid.AddDays(-27);
        (await db.Reviews.SingleAsync()).CreatedUtc = paid;
        db.Add(new Payment { Id = 1, BookingId = 1, StatusId = PaymentStates.Paid, Amount = 15, PaidUtc = paid });
        db.Add(new Refund { PaymentId = 1, StatusId = RefundStates.Refunded, Amount = 15,
            RefundedUtc = paid.AddMinutes(1), Reason = "Test" });
        db.Add(new TimeSlot { Id = 2, CourtId = 1, RateId = 1, StartUtc = paid.AddHours(-2), Enabled = true });
        await db.SaveChangesAsync();
        var jan = await client.GetFromJsonAsync<DashboardDto>(Reports + "dashboard" + January + "&centerId=1");
        Assert.Equal(new DashboardDto(15, 0, 15, 1, 2, 1, 50, 4, 1), jan);
        var feb = await client.GetFromJsonAsync<DashboardDto>(Reports + "dashboard?from=2025-02-01&through=2025-02-01");
        Assert.Equal(new DashboardDto(0, 15, -15, 0, 0, 0, null, null, 0), feb);
    }

    [Fact]
    public async Task DownloadBothReportsForDemoCatalog()
    {
        using var scope = app.Services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<SportlyContext>();
        await DemoData.PopulateEmptyAsync(db, new DateTime(2025, 1, 16, 12, 0, 0, DateTimeKind.Utc));
        await Login("desktop", "test");
        foreach (var name in new[] { "finance.pdf", "capacity.pdf" })
        {
            var response = await client.GetAsync(Reports + name + January);
            Assert.Equal(OK, response.StatusCode);
            Assert.Equal("application/pdf", response.Content.Headers.ContentType!.MediaType);
            Assert.Equal("attachment", response.Content.Headers.ContentDisposition!.DispositionType);
            var data = await response.Content.ReadAsByteArrayAsync();
            Assert.True(data.AsSpan().StartsWith("%PDF-"u8));
            if (Environment.GetEnvironmentVariable("SPORTLY_SAMPLE_DIR") is string output)
                await File.WriteAllBytesAsync(Path.Combine(output, name), data);
        }
    }
}
