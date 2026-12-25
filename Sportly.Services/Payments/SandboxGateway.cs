using System.Globalization;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text;
using System.Text.Json;
using System.Text.RegularExpressions;

namespace Sportly.Services.Payments;

public sealed class SandboxOptions
{
    public string ClientId { get; init; } = "";
    public string Secret { get; init; } = "";
    public string ReturnUrl { get; init; } = "";
    public string CancelUrl { get; init; } = "";
    public bool Enabled => !string.IsNullOrWhiteSpace(ClientId) && !string.IsNullOrWhiteSpace(Secret);
    public bool LocalDevelopment { get; set; }
    public bool CheckoutReady => Enabled && ((IsHttps(ReturnUrl) && IsHttps(CancelUrl) && ReturnUrl != CancelUrl)
        || (LocalDevelopment && ReturnUrl == "http://localhost:5000/paypal/return"
            && CancelUrl == "http://localhost:5000/paypal/cancel"));
    private static bool IsHttps(string url) => Uri.TryCreate(url, UriKind.Absolute, out var uri)
        && uri.Scheme == Uri.UriSchemeHttps && uri.UserInfo.Length == 0;
}

public record SandboxOrder(string Id, string Status, string? ApprovalUrl, string? CaptureId, string? CaptureStatus);
public record SandboxRefund(string Id, string Status);

internal sealed class CaptureBlockedException(string? debugId) : BusinessException(
    "PayPal je odbio naplatu (COMPLIANCE_VIOLATION). Obratite se PayPal podršci." +
    (debugId == null ? "" : $" Debug ID: {debugId}"), 422);

public sealed class SandboxGateway(HttpClient http, SandboxOptions options)
{
    public const string Currency = "EUR";
    private static readonly Uri Endpoint = new("https://api-m.sandbox.paypal.com/");
    private static BusinessException Invalid() => new("PayPal odgovor ne odgovara očekivanoj transakciji.", 502);

    public void RequireSetup(bool checkout = false)
    {
        if (!options.Enabled || (checkout && !options.CheckoutReady))
            throw new BusinessException("Podesite PayPal Sandbox podatke i povratne adrese.", 503);
    }

    private static string Id(string? id) =>
        id != null && Regex.IsMatch(id, @"\A[A-Z0-9]{5,64}\z") ? id : throw Invalid();

    private static string Field(JsonElement json, string name) =>
        json.TryGetProperty(name, out var value) && value.ValueKind == JsonValueKind.String
            ? value.GetString()! : throw Invalid();

    private static void CheckAmount(JsonElement json, decimal expected)
    {
        if (!json.TryGetProperty("amount", out var amount) || Field(amount, "currency_code") != Currency ||
            !decimal.TryParse(Field(amount, "value"), NumberStyles.AllowDecimalPoint, CultureInfo.InvariantCulture, out var value)
            || value != expected) throw Invalid();
    }

    private static object Money(decimal amount) =>
        new { currency_code = Currency, value = amount.ToString("F2", CultureInfo.InvariantCulture) };

    private async Task<JsonElement> SendAsync(HttpRequestMessage request, CancellationToken ct)
    {
        try
        {
            using var response = await http.SendAsync(request, ct);
            if ((int)response.StatusCode == 422 && request.RequestUri!.AbsolutePath.EndsWith("/capture", StringComparison.Ordinal))
            {
                var error = await response.Content.ReadFromJsonAsync<JsonElement>(ct);
                if (error.ValueKind == JsonValueKind.Object && error.TryGetProperty("details", out var details)
                    && details.ValueKind == JsonValueKind.Array && details.EnumerateArray().Any(d =>
                        d.ValueKind == JsonValueKind.Object && d.TryGetProperty("issue", out var issue)
                        && issue.ValueKind == JsonValueKind.String && issue.GetString() == "COMPLIANCE_VIOLATION"))
                {
                    var id = error.TryGetProperty("debug_id", out var value) && value.ValueKind == JsonValueKind.String
                        ? value.GetString() : null;
                    if (string.IsNullOrWhiteSpace(id) && response.Headers.TryGetValues("PayPal-Debug-Id", out var ids))
                        id = ids.FirstOrDefault();
                    throw new CaptureBlockedException(id != null && Regex.IsMatch(id, @"\A[a-zA-Z0-9_-]{1,64}\z") ? id : null);
                }
            }
            if (!response.IsSuccessStatusCode)
                throw new BusinessException($"PayPal Sandbox nije potvrdio zahtjev (HTTP {(int)response.StatusCode}).", 502);
            return await response.Content.ReadFromJsonAsync<JsonElement>(ct);
        }
        catch (JsonException) { throw Invalid(); }
        catch (HttpRequestException) { throw new BusinessException("PayPal Sandbox trenutno nije dostupan.", 503); }
        catch (OperationCanceledException) when (!ct.IsCancellationRequested)
        { throw new BusinessException("Isteklo je vrijeme čekanja na PayPal odgovor.", 504); }
    }

    private string? accessToken;
    private async Task<JsonElement> CallAsync(string path, object? body, string? key, CancellationToken ct)
    {
        RequireSetup();
        if (accessToken == null)
        {
            using var auth = new HttpRequestMessage(HttpMethod.Post, new Uri(Endpoint,"v1/oauth2/token"));
            auth.Headers.Authorization = new AuthenticationHeaderValue("Basic",
                Convert.ToBase64String(Encoding.UTF8.GetBytes(options.ClientId + ":" + options.Secret)));
            auth.Content = new FormUrlEncodedContent(new Dictionary<string,string> { ["grant_type"] = "client_credentials" });
            accessToken = Field(await SendAsync(auth, ct), "access_token");
        }
        using var request = new HttpRequestMessage(body == null ? HttpMethod.Get : HttpMethod.Post, new Uri(Endpoint, path));
        request.Headers.Authorization = new AuthenticationHeaderValue("Bearer", accessToken);
        if (body != null)
        {
            request.Headers.Add("PayPal-Request-Id", key);
            request.Headers.Add("Prefer", "return=representation");
            request.Content = JsonContent.Create(body);
        }
        return await SendAsync(request, ct);
    }

    public async Task<SandboxOrder> CreateAsync(Guid key, decimal amount, CancellationToken ct)
    {
        RequireSetup(true);
        var data = await CallAsync("v2/checkout/orders", new
        {
            intent = "CAPTURE",
            purchase_units = new[] { new { custom_id = key.ToString("N"), amount = Money(amount) } },
            payment_source = new { paypal = new { experience_context = new
            {
                shipping_preference = "NO_SHIPPING", user_action = "PAY_NOW",
                return_url = options.ReturnUrl, cancel_url = options.CancelUrl
            } } }
        }, "o-" + key.ToString("N"), ct);
        return ParseOrder(data, null, key, amount);
    }

    public async Task<SandboxOrder> ReadAsync(string id, Guid key, decimal amount, CancellationToken ct) =>
        ParseOrder(await CallAsync($"v2/checkout/orders/{Id(id)}", null, null, ct), id, key, amount);

    public async Task<SandboxOrder> CaptureAsync(string id, Guid key, decimal amount, CancellationToken ct)
    {
        await CallAsync($"v2/checkout/orders/{Id(id)}/capture", new {}, "c-" + key.ToString("N"), ct);
        return await ReadAsync(id, key, amount, ct);
    }

    private static SandboxOrder ParseOrder(JsonElement data, string? expected, Guid key, decimal amount)
    {
        var id = Id(Field(data,"id"));
        var status = Field(data,"status");
        if (expected != null && expected != id) throw Invalid();
        string? approval = null, captureId = null, captureStatus = null;
        if (data.TryGetProperty("links",out var links))
            foreach (var link in links.EnumerateArray())
            {
                if (Field(link,"rel") is not ("payer-action" or "approve")) continue;
                if (!Uri.TryCreate(Field(link,"href"), UriKind.Absolute, out var uri) || uri.Scheme != "https" ||
                    uri.Host is not ("www.sandbox.paypal.com" or "sandbox.paypal.com") ||
                    uri.UserInfo.Length > 0 || !uri.IsDefaultPort) throw Invalid();
                approval = uri.AbsoluteUri;
            }
        if (expected != null || data.TryGetProperty("purchase_units",out _))
        {
            if (!data.TryGetProperty("purchase_units",out var units) || units.GetArrayLength()!=1) throw Invalid();
            var unit = units[0];
            if (Field(unit,"custom_id") != key.ToString("N")) throw Invalid();
            CheckAmount(unit, amount);
            if (unit.TryGetProperty("payments",out var payments) && payments.TryGetProperty("captures",out var captures)
                && captures.GetArrayLength() > 0)
            {
                if (captures.GetArrayLength()!=1) throw Invalid();
                var capture = captures[0];
                CheckAmount(capture, amount);
                captureId = Id(Field(capture,"id"));
                captureStatus = Field(capture,"status");
            }
        }
        return new(id,status,approval,captureId,captureStatus);
    }

    public async Task<SandboxRefund> RefundAsync(string captureId, Guid key, string? refundId, decimal amount, CancellationToken ct)
    {
        var data = refundId == null
            ? await CallAsync($"v2/payments/captures/{Id(captureId)}/refund", new { amount = Money(amount) },key.ToString("N"),ct)
            : await CallAsync($"v2/payments/refunds/{Id(refundId)}", null, null, ct);
        var id = Id(Field(data,"id"));
        if (refundId != null && id != refundId) throw Invalid();
        CheckAmount(data, amount);
        return new(id, Field(data,"status"));
    }
}
