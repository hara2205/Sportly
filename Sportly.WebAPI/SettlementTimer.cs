using Sportly.Services.Payments;

namespace Sportly.WebAPI;

public sealed class SettlementTimer(IServiceScopeFactory scopes, SandboxOptions options,
    ILogger<SettlementTimer> logger) : BackgroundService
{
    protected override async Task ExecuteAsync(CancellationToken ct)
    {
        if (!options.Enabled) return;
        using var timer = new PeriodicTimer(TimeSpan.FromSeconds(30));
        while (await timer.WaitForNextTickAsync(ct))
        {
            try
            {
                await using var batch = scopes.CreateAsyncScope();
                var items = await batch.ServiceProvider.GetRequiredService<SettlementQueue>().DueAsync(ct);
                foreach (var item in items)
                {
                    try
                    {
                        await using var scope = scopes.CreateAsyncScope();
                        await scope.ServiceProvider.GetRequiredService<SettlementQueue>().RunAsync(item,ct);
                    }
                    catch (Exception ex) when (!ct.IsCancellationRequested)
                    {
                        logger.LogError(ex,"PayPal provjera nije uspjela za {Item}",item);
                    }
                }
            }
            catch (Exception ex) when (!ct.IsCancellationRequested)
            {
                logger.LogError(ex,"Neuspješno učitavanje PayPal provjera.");
            }
        }
    }
}
