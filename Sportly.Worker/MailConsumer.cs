using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.Hosting;
using Microsoft.Extensions.Logging;
using RabbitMQ.Client;
using RabbitMQ.Client.Events;
using Sportly.Common.Services;
using System.Net;
using System.Net.Mail;
using System.Text.Json;

namespace Sportly.Worker;

public sealed class MailConsumer(BrokerOptions options, IConfiguration config, ILogger<MailConsumer> log) : BackgroundService
{
    private readonly string host = config["Smtp:Host"] ?? throw new InvalidOperationException("Smtp__Host");
    private readonly string sender = config["Smtp:From"] ?? throw new InvalidOperationException("Smtp__From");
    private readonly string? username = config["Smtp:Username"];
    private readonly string? password = config["Smtp:Password"];
    private readonly int port = config.GetValue<int>("Smtp:Port");
    private readonly bool tls = config.GetValue<bool>("Smtp:UseSsl");
    private readonly HashSet<Guid> delivered = [];
    private readonly Queue<Guid> recent = new();

    private async Task DeliverAsync(ReadOnlyMemory<byte> bytes, CancellationToken ct)
    {
        var item = JsonSerializer.Deserialize<BookingMail>(bytes.Span) ?? throw new InvalidDataException();
        if (delivered.Contains(item.MessageKey)) return;
        using var client = new SmtpClient(host,port) { EnableSsl = tls };
        if (!string.IsNullOrEmpty(username)) client.Credentials = new NetworkCredential(username,password);
        using var mail = new MailMessage(sender,item.Recipient,item.Title,item.Body);
        mail.Headers.Add("X-Sportly-Message",item.MessageKey.ToString());
        using var timeout = CancellationTokenSource.CreateLinkedTokenSource(ct);
        timeout.CancelAfter(TimeSpan.FromSeconds(20));
        await client.SendMailAsync(mail,timeout.Token);
        delivered.Add(item.MessageKey);
        recent.Enqueue(item.MessageKey);
        if (recent.Count > 4096) delivered.Remove(recent.Dequeue());
    }

    protected override async Task ExecuteAsync(CancellationToken ct)
    {
        var delay = 1;
        while (!ct.IsCancellationRequested)
        {
            try
            {
                await using var connection = await options.ConnectAsync(ct);
                await using var channel = await connection.CreateChannelAsync(cancellationToken:ct);
                await options.DeclareAsync(channel,ct);
                await channel.BasicQosAsync(0,1,false,ct);
                var consumer = new AsyncEventingBasicConsumer(channel);
                consumer.ReceivedAsync += async (_,args) =>
                {
                    for (int attempt = 0; attempt < 5; attempt++)
                    {
                        try { await DeliverAsync(args.Body,ct); }
                        catch (Exception ex) when (!ct.IsCancellationRequested)
                        {
                            log.LogError(ex,"Poruka {Id}, pokušaj {Attempt}",args.BasicProperties.MessageId,attempt+1);
                            if (attempt == 4)
                            {
                                await channel.BasicRejectAsync(args.DeliveryTag,false,ct);
                                return;
                            }
                            await Task.Delay(TimeSpan.FromSeconds(1 << attempt),ct);
                            continue;
                        }
                        await channel.BasicAckAsync(args.DeliveryTag,false,ct);
                        return;
                    }
                };
                await channel.BasicConsumeAsync(options.Queue,false,consumer,ct);
                log.LogInformation("Worker prati red {Queue}",options.Queue);
                delay = 1;
                while (channel.IsOpen && consumer.IsRunning) await Task.Delay(1000,ct);
                log.LogWarning("Prekinuta veza s redom {Queue}",options.Queue);
            }
            catch (Exception ex) when (!ct.IsCancellationRequested)
            {
                log.LogError(ex,"Ponovno povezivanje Workera za {Seconds} s",delay);
                await Task.Delay(TimeSpan.FromSeconds(delay),ct);
                delay = Math.Min(delay*2,60);
            }
        }
    }
}
