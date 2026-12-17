using Sportly.Services;

namespace Sportly.WebAPI;

public sealed class ReservationTimer(IServiceScopeFactory scopes, ILogger<ReservationTimer> log) : BackgroundService
{
    protected override async Task ExecuteAsync(CancellationToken ct)
    {
        using var timer = new PeriodicTimer(TimeSpan.FromSeconds(30));
        while (await timer.WaitForNextTickAsync(ct))
        {
            try
            {
                await using var scope = scopes.CreateAsyncScope();
                var count = await scope.ServiceProvider.GetRequiredService<BookingExpiry>().RunAsync(ct);
                await scope.ServiceProvider.GetRequiredService<BookingReminders>().RunAsync(ct);
                if (count > 0) log.LogInformation("Isteklo rezervacija: {Count}", count);
            }
            catch (OperationCanceledException) when (ct.IsCancellationRequested) { return; }
            catch (Exception ex) { log.LogError(ex, "Greška pri provjeri isteka rezervacija."); }
        }
    }
}
