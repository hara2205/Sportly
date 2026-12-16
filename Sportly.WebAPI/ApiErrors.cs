using Microsoft.Data.SqlClient;
using Microsoft.EntityFrameworkCore;
using Sportly.Services;

namespace Sportly.WebAPI;

public sealed class ApiErrors(RequestDelegate next, ILogger<ApiErrors> logger)
{
    public async Task InvokeAsync(HttpContext context)
    {
        try { await next(context); }
        catch (OperationCanceledException) when (context.RequestAborted.IsCancellationRequested) { }
        catch (Exception ex) when (!context.Response.HasStarted)
        {
            var (status, message) = ex switch
            {
                BusinessException b => (b.Status, b.Message),
                SqlException { Number: 1205 } or DbUpdateException { InnerException: SqlException { Number: 1205 } } =>
                    (409, "Istovremena izmjena. Osvježite prikaz i pokušajte ponovo."),
                DbUpdateConcurrencyException => (409, "Zapis je izmijenjen. Osvježite prikaz."),
                DbUpdateException { InnerException: SqlException { Number: 547 } } =>
                    (409, "Provjerite povezane podatke. Zapis u upotrebi nije moguće obrisati."),
                DbUpdateException { InnerException: SqlException { Number: 2601 or 2627 } } =>
                    (409, "Zapis s istom vrijednošću već postoji."),
                _ => (500, "Greška na serveru. Pokušajte ponovo.")
            };
            if (status >= 500)
                logger.LogError(ex, "Zahtjev {Method} {Path}, ID {Trace}", context.Request.Method,
                    context.Request.Path, context.TraceIdentifier);
            await Results.Problem(statusCode: status, title: message,
                extensions: new Dictionary<string, object?> { ["traceId"] = context.TraceIdentifier }).ExecuteAsync(context);
        }
    }
}
