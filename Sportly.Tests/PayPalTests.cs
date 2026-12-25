using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Sportly.Model;
using Sportly.Services;
using Sportly.Services.Database;
using Sportly.Services.Payments;
using Xunit;
using static System.Net.HttpStatusCode;

namespace Sportly.Tests;

public sealed partial class ApiTests
{
    private readonly PayPalTransport paypal = new();

    private sealed class PayPalTransport : HttpMessageHandler
    {
        public bool Enabled;
        public int Orders, Captures, Refunds;
        public bool Blocked, Approved, WrongAmount, PendingRefund, LoseReply;
        public Action? OnCapture;
        private string? custom;
        public string? Currency;
        private bool captured;
        public string? RefundKey;
        private static HttpResponseMessage Json(object body) => new(OK) { Content = JsonContent.Create(body) };
        protected override async Task<HttpResponseMessage> SendAsync(HttpRequestMessage request, CancellationToken ct)
        {
            Assert.Equal("api-m.sandbox.paypal.com",request.RequestUri!.Host);
            var path = request.RequestUri.AbsolutePath;
            var money = new { currency_code = Currency ?? "EUR", value = WrongAmount ? "10.00" : "15.00" };
            if (path == "/v1/oauth2/token")
            {
                Assert.Equal("Basic",request.Headers.Authorization!.Scheme);
                return Json(new { access_token = "test" });
            }
            Assert.Equal("Bearer",request.Headers.Authorization!.Scheme);
            if (request.Method == HttpMethod.Post) Assert.True(request.Headers.Contains("PayPal-Request-Id"));
            switch (path)
            {
                case "/v2/checkout/orders":
                    Orders++;
                    var input = await request.Content!.ReadFromJsonAsync<JsonElement>(ct);
                    var unit = input.GetProperty("purchase_units")[0];
                    custom = unit.GetProperty("custom_id").GetString();
                    Assert.Equal("15.00",unit.GetProperty("amount").GetProperty("value").GetString());
                    Assert.Equal("EUR",unit.GetProperty("amount").GetProperty("currency_code").GetString());
                    break;
                case "/v2/checkout/orders/ORDER123": break;
                case "/v2/checkout/orders/ORDER123/capture":
                    Assert.True(Approved);
                    if (Blocked) return new HttpResponseMessage(UnprocessableEntity)
                    {
                        Content = JsonContent.Create(new { debug_id = "ab123456789cd", details = new[] { new { issue = "COMPLIANCE_VIOLATION" } } })
                    };
                    captured = true;
                    Captures++;
                    OnCapture?.Invoke();
                    if (LoseReply) throw new HttpRequestException("test");
                    return Json(new { id = "ORDER123", status = "COMPLETED" });
                case "/v2/payments/captures/CAP123/refund":
                    Refunds++;
                    RefundKey = request.Headers.GetValues("PayPal-Request-Id").Single();
                    var refund = await request.Content!.ReadFromJsonAsync<JsonElement>(ct);
                    Assert.Equal("15.00",refund.GetProperty("amount").GetProperty("value").GetString());
                    return Json(new { id = "REFUND123", status = PendingRefund ? "PENDING" : "COMPLETED", amount = money });
                case "/v2/payments/refunds/REFUND123":
                    return Json(new { id = "REFUND123", status = "COMPLETED", amount = money });
                default: throw new InvalidOperationException(path);
            }
            object[] captures = captured ? [new { id = "CAP123", status = "COMPLETED", amount = money }] : [];
            return Json(new { id = "ORDER123", status = captured ? "COMPLETED" : Approved ? "APPROVED" : "PAYER_ACTION_REQUIRED",
                links = new[] { new { rel = "payer-action", href = "https://www.sandbox.paypal.com/checkoutnow?token=ORDER123" } },
                purchase_units = new[] { new { custom_id = custom, amount = money, payments = new { captures } } } });
        }
    }

    private async Task<string> StartPayPal()
    {
        paypal.Enabled = true;
        var booking = await Reserve(await PrepareSlot(),PaymentMethods.PayPal);
        var url = $"{BookingsUrl}/{booking.Id}/payment";
        Assert.Equal(OK,(await client.PostAsync(url+"/paypal/order",null)).StatusCode);
        return url;
    }

    private async Task CheckDue()
    {
        using var scope = app.Services.CreateScope();
        var q = scope.ServiceProvider.GetRequiredService<SettlementQueue>();
        var item = Assert.Single(await q.DueAsync(default));
        await q.RunAsync(item,default);
    }

    [Fact]
    public async Task OrderAndCaptureAreIdempotentAndRefundWaitsForProvider()
    {
        var path = await StartPayPal();
        Assert.Equal(OK,(await client.PostAsync(path+"/paypal/order",null)).StatusCode);
        Assert.Equal(1,paypal.Orders);
        var capture = path+"/paypal/capture";
        Assert.Equal(Conflict,(await client.PostAsync(capture,null)).StatusCode);
        paypal.Approved = true;
        Assert.Equal(OK,(await client.PostAsync(capture,null)).StatusCode);
        Assert.Equal(OK,(await client.PostAsync(capture,null)).StatusCode);
        Assert.Equal(1,paypal.Captures);
        var result = (await client.GetFromJsonAsync<SettlementDto>(path))!;
        Assert.Equal(BookingStates.Confirmed,result.BookingStatusId);
        Assert.Equal("CAP123",result.TransactionId);
        Assert.Equal(Forbidden,(await client.PostAsync(path+"/paypal/refund",null)).StatusCode);
        Assert.Equal(OK,(await client.PostAsJsonAsync($"{BookingsUrl}/{result.BookingId}/cancel",new {})).StatusCode);
        paypal.PendingRefund = true;
        await CheckDue();
        Assert.Equal(RefundStates.Pending,(await client.GetFromJsonAsync<SettlementDto>(path))!.RefundStatusId);
        Clock.Now = Clock.Now.AddMinutes(3);
        await CheckDue();
        Assert.Equal(RefundStates.Refunded,(await client.GetFromJsonAsync<SettlementDto>(path))!.RefundStatusId);
        await Login("desktop","test");
        Assert.Equal(OK,(await client.PostAsync(path+"/paypal/refund",null)).StatusCode);
        Assert.Equal(1,paypal.Refunds);
        Assert.True(Guid.TryParse(paypal.RefundKey,out _));
    }

    [Fact]
    public async Task InvalidValuesAndExpiredOrdersCannotBeCaptured()
    {
        var path = await StartPayPal();
        paypal.Approved = true;
        paypal.Currency = "USD";
        Assert.Equal(BadGateway,(await client.PostAsync(path+"/paypal/capture",null)).StatusCode);
        paypal.Currency = "EUR";
        paypal.WrongAmount = true;
        Assert.Equal(BadGateway,(await client.PostAsync(path+"/paypal/capture",null)).StatusCode);
        Clock.Now = Clock.Now.AddMinutes(16);
        Assert.Equal(Conflict,(await client.PostAsync(path+"/paypal/capture",null)).StatusCode);
        Assert.Equal(0,paypal.Captures);
    }

    [Fact]
    public async Task LateCaptureTriggersRefundWithoutRebooking()
    {
        var path = await StartPayPal();
        paypal.Approved = true;
        paypal.OnCapture = () => Clock.Now = Clock.Now.AddMinutes(16);
        Assert.Equal(OK,(await client.PostAsync(path+"/paypal/capture",null)).StatusCode);
        var status = (await client.GetFromJsonAsync<SettlementDto>(path))!;
        Assert.Equal(BookingStates.Cancelled,status.BookingStatusId);
        Assert.Equal(RefundStates.Pending,status.RefundStatusId);
        await CheckDue();
        Assert.Equal(1,paypal.Refunds);
    }

    [Fact]
    public async Task LostCaptureResponseRecoveredWithGetOnly()
    {
        var path = await StartPayPal();
        paypal.Approved = true;
        paypal.LoseReply = true;
        Assert.Equal(ServiceUnavailable,(await client.PostAsync(path+"/paypal/capture",null)).StatusCode);
        Clock.Now = Clock.Now.AddMinutes(2);
        await CheckDue();
        Assert.Equal(BookingStates.Confirmed,(await client.GetFromJsonAsync<SettlementDto>(path))!.BookingStatusId);
        Assert.Equal(1,paypal.Captures);
    }

    [Fact]
    public async Task MissingConfigurationDoesNotOpenPayment()
    {
        var b = await Reserve(await PrepareSlot(),PaymentMethods.PayPal);
        Assert.Equal(ServiceUnavailable,(await client.PostAsync($"{BookingsUrl}/{b.Id}/payment/paypal/order",null)).StatusCode);
        using var scope = app.Services.CreateScope();
        Assert.False(await scope.ServiceProvider.GetRequiredService<SportlyContext>().Payments.AnyAsync());
    }

    [Fact]
    public async Task CashRefundRequiresAdminAndNeverCallsPayPal()
    {
        var booking = await Reserve(await PrepareSlot());
        var path = $"{BookingsUrl}/{booking.Id}";
        await Login("desktop", "test");
        Assert.Equal(OK,(await client.PostAsync(path+"/confirm",null)).StatusCode);
        Assert.Equal(OK,(await client.PostAsync(path+"/cash",null)).StatusCode);
        await Login();
        Assert.Equal(OK,(await client.PostAsJsonAsync(path+"/cancel",new {})).StatusCode);
        var url = path+"/payment/cash/refund";
        Assert.Equal(Forbidden,(await client.PostAsync(url,null)).StatusCode);
        await Login("desktop", "test");
        Assert.Equal(Conflict,(await client.PostAsync(path+"/payment/paypal/refund",null)).StatusCode);
        Assert.Equal(OK,(await client.PostAsync(url,null)).StatusCode);
        Assert.Equal(OK,(await client.PostAsync(url,null)).StatusCode);
        var status = await client.GetFromJsonAsync<SettlementDto>(path+"/payment");
        Assert.Equal(RefundStates.Refunded,status!.RefundStatusId);
        Assert.Equal(0,paypal.Refunds);
        using var scope = app.Services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<SportlyContext>();
        Assert.Equal(1,await db.OutboxMessages.CountAsync(m => m.EventType == "RefundCompleted"));
    }

    [Fact]
    public async Task DemoOrdersAreNeverSentToSandbox()
    {
        paypal.Enabled = true;
        var b = await Reserve(await PrepareSlot(),PaymentMethods.PayPal);
        using var scope = app.Services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<SportlyContext>();
        db.Add(new Payment { BookingId = b.Id, Amount = b.QuotedAmount, StatusId = PaymentStates.Pending,
            CreatedUtc = Clock.Now.UtcDateTime, OrderId = "DEMO-ORDER-20" });
        await db.SaveChangesAsync();
        var path = $"{BookingsUrl}/{b.Id}/payment/paypal/";
        Assert.Equal(Conflict,(await client.PostAsync(path+"order",null)).StatusCode);
        Assert.Equal(Conflict,(await client.PostAsync(path+"capture",null)).StatusCode);
        Assert.Equal(0,paypal.Orders);
        Assert.Equal(0,paypal.Captures);
    }

    [Fact]
    public async Task SandboxReturnsDoNotProcessPaymentsOrReflectQueryData()
    {
        foreach (var route in new[] { "return", "cancel" })
        {
            var response = await client.GetAsync("/paypal/"+route+"?token=UNTRUSTED123&PayerID=EXAMPLE");
            Assert.Equal(OK, response.StatusCode);
            Assert.True(response.Headers.CacheControl!.NoStore);
            Assert.DoesNotContain("UNTRUSTED123", await response.Content.ReadAsStringAsync());
            Assert.Contains("sportly://paypal/" + route, await response.Content.ReadAsStringAsync());
        }
        Assert.Equal(0, paypal.Captures);
        Assert.Equal(0, paypal.Refunds);
    }

    [Theory]
    [InlineData(false, "http://localhost:5000/paypal/return", false)]
    [InlineData(true, "http://localhost:5000/paypal/return", true)]
    [InlineData(true, "http://localhost:5000/paypal/cancel", false)]
    [InlineData(true, "http://example.invalid/paypal/return", false)]
    public void OnlyKnownDevelopmentRoutesAcceptHttp(bool development, string url, bool ready)
    {
        var settings = new SandboxOptions { ClientId = "test", Secret = "test", LocalDevelopment = development,
            ReturnUrl = url, CancelUrl = "http://localhost:5000/paypal/cancel" };
        Assert.Equal(ready, settings.CheckoutReady);
    }

    [Fact]
    public async Task ExplicitComplianceBlockDoesNotQueueACaptureOrRefund()
    {
        var path = await StartPayPal();
        paypal.Approved = true;
        paypal.Blocked = true;
        var response = await client.PostAsync(path+"/paypal/capture",null);
        Assert.Equal(UnprocessableEntity,response.StatusCode);
        Assert.Contains("COMPLIANCE_VIOLATION",await response.Content.ReadAsStringAsync());
        Assert.Contains("Debug ID: ab123456789cd",await response.Content.ReadAsStringAsync());
        var status = await client.GetFromJsonAsync<SettlementDto>(path);
        Assert.Equal(PaymentStates.Failed,status!.PaymentStatusId);
        Assert.Null(status.TransactionId);
        Assert.Null(status.RefundStatusId);
        using var scope = app.Services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<SportlyContext>();
        Assert.Null((await db.Payments.SingleAsync()).NextCheckUtc);
    }
}
