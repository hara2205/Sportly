using RabbitMQ.Client;

namespace Sportly.Common.Services;

public record BookingMail(Guid MessageKey, string Recipient, string Title, string Body);

public sealed class BrokerOptions
{
    public string Host { get; init; } = "";
    public int Port { get; init; } = 5672;
    public string Username { get; init; } = "";
    public string Password { get; init; } = "";
    public string Queue { get; init; } = "sportly.notifications";
    public bool Enabled => Host.Length > 0;

    public async Task<IConnection> ConnectAsync(CancellationToken ct) =>
        await new ConnectionFactory { HostName = Host, Port = Port, UserName = Username,
            Password = Password, AutomaticRecoveryEnabled = false }.CreateConnectionAsync(ct);

    public async Task DeclareAsync(IChannel channel, CancellationToken ct)
    {
        await channel.QueueDeclareAsync(Queue + ".failed", true, false, false, cancellationToken: ct);
        await channel.QueueDeclareAsync(Queue, true, false, false, new Dictionary<string,object?>
        {
            ["x-dead-letter-exchange"] = "",
            ["x-dead-letter-routing-key"] = Queue + ".failed"
        }, cancellationToken: ct);
    }
}
