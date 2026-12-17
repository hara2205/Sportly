using System.Text.Json;
using Microsoft.EntityFrameworkCore;
using RabbitMQ.Client;
using Sportly.Common.Services;
using Sportly.Services.Database;

namespace Sportly.WebAPI;

public sealed class OutboxPublisher(BrokerOptions options, IServiceScopeFactory scopes,
    ILogger<OutboxPublisher> log) : BackgroundService
{
    protected override async Task ExecuteAsync(CancellationToken ct)
    {
        if (!options.Enabled)
        {
            log.LogWarning("RabbitMQ nije konfigurisan. Poruke ostaju u bazi.");
            return;
        }
        int delay = 1;
        while (!ct.IsCancellationRequested)
        {
            try
            {
                await using var connection = await options.ConnectAsync(ct);
                await using var channel = await connection.CreateChannelAsync(new CreateChannelOptions(true,true), ct);
                await options.DeclareAsync(channel,ct);
                while (channel.IsOpen && !ct.IsCancellationRequested)
                {
                    await using var scope = scopes.CreateAsyncScope();
                    var db = scope.ServiceProvider.GetRequiredService<SportlyContext>();
                    var now = DateTime.UtcNow;
                    var rows = await (from m in db.OutboxMessages
                        join n in db.Notifications on m.MessageKey equals n.MessageKey
                        join u in db.Users on n.UserId equals u.Id
                        where m.PublishedUtc == null && m.AvailableUtc <= now
                        orderby m.Id select new { Message = m, u.Email, n.Title, n.Body }).Take(25).ToListAsync(ct);
                    foreach (var row in rows)
                    {
                        var m = row.Message;
                        try
                        {
                            var mail = new BookingMail(m.MessageKey,row.Email,row.Title,row.Body);
                            var props = new BasicProperties { Persistent = true, ContentType = "application/json",
                                MessageId = m.MessageKey.ToString(), Type = m.EventType };
                            await channel.BasicPublishAsync("",options.Queue,true,props,
                                JsonSerializer.SerializeToUtf8Bytes(mail),ct);
                            m.PublishedUtc = DateTime.UtcNow;
                            m.LastError = null;
                        }
                        catch (Exception ex) when (!ct.IsCancellationRequested)
                        {
                            m.Attempts++;
                            m.LastError = ex.GetType().Name;
                            m.AvailableUtc = DateTime.UtcNow.AddSeconds(1 << Math.Min(8,m.Attempts-1));
                            log.LogError(ex,"Neuspješno slanje poruke {Key}",m.MessageKey);
                            await db.SaveChangesAsync(ct);
                            throw;
                        }
                    }
                    if (rows.Count > 0) await db.SaveChangesAsync(ct);
                    delay = 1;
                    if (rows.Count < 25) await Task.Delay(2000,ct);
                }
            }
            catch (Exception ex) when (!ct.IsCancellationRequested)
            {
                log.LogError(ex,"Ponovno povezivanje izdavača za {Seconds} s",delay);
                await Task.Delay(TimeSpan.FromSeconds(delay),ct);
                delay = Math.Min(delay*2,60);
            }
        }
    }
}
