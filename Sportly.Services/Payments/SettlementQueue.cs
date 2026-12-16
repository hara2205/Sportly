using Microsoft.EntityFrameworkCore;
using Sportly.Services.Database;

namespace Sportly.Services.Payments;

public record CheckItem(int Id, bool Refund);

public sealed class SettlementQueue(SportlyContext db, TimeProvider clock, PaymentService service)
{
    public async Task<List<CheckItem>> DueAsync(CancellationToken ct)
    {
        var now = clock.GetUtcNow().UtcDateTime;
        var tasks = await db.Refunds.Where(r => r.IsAutomatic && r.NextCheckUtc <= now)
            .OrderBy(r => r.NextCheckUtc).Take(20).Select(r => new CheckItem(r.Id,true)).ToListAsync(ct);
        tasks.AddRange(await db.Payments.Where(p => p.NextCheckUtc <= now)
            .OrderBy(p => p.NextCheckUtc).Take(20).Select(p => new CheckItem(p.Id,false)).ToListAsync(ct));
        return tasks;
    }

    public Task RunAsync(CheckItem item, CancellationToken ct) => item.Refund
        ? service.SettleRefundAsync(item.Id,null,ct) : service.CheckPaymentAsync(item.Id,ct);
}
