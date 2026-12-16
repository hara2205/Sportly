using System.Net;
using System.Net.Mail;
using Sportly.Services;

namespace Sportly.WebAPI.Security;

public sealed class RecoveryMail(IConfiguration config) : IRecoveryMail
{
    private readonly string? host = config["Smtp:Host"];
    private readonly string? sender = config["Smtp:From"];
    private readonly string? username = config["Smtp:Username"];
    private readonly string? password = config["Smtp:Password"];
    private readonly int port = config.GetValue<int>("Smtp:Port");
    private readonly bool tls = config.GetValue<bool>("Smtp:UseSsl");

    public bool Ready => !string.IsNullOrWhiteSpace(host) && !string.IsNullOrWhiteSpace(sender) && port > 0;

    public async Task SendAsync(string address, string code, CancellationToken ct)
    {
        using var smtp = new SmtpClient(host!, port) { EnableSsl = tls };
        if (!string.IsNullOrEmpty(username)) smtp.Credentials = new NetworkCredential(username, password);
        using var message = new MailMessage(sender!, address, "Sportly – promjena lozinke",
            $"Vaš jednokratni kod vrijedi 15 minuta.\n\n{code}\n\nAko niste tražili promjenu, zanemarite poruku.");
        await smtp.SendMailAsync(message, ct);
    }
}
