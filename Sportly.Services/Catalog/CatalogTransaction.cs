using System.Data;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Storage;
using Sportly.Services.Database;

namespace Sportly.Services.Catalog;

internal static class CatalogTransaction
{
    internal static async Task<IDbContextTransaction?> BeginCatalogAsync(this SportlyContext db, CancellationToken ct)
    {
        if (!db.Database.IsRelational()) return null;
        return await db.Database.BeginTransactionAsync(IsolationLevel.Serializable, ct);
    }
}
