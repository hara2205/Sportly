using Microsoft.EntityFrameworkCore;
using Sportly.Services.Database;

var builder = WebApplication.CreateBuilder(args);
var connection = builder.Configuration.GetConnectionString("Sportly")
    ?? @"Server=(localdb)\MSSQLLocalDB;Database=220378;Integrated Security=True";
builder.Services.AddDbContext<SportlyContext>(o => o.UseSqlServer(connection));
var app = builder.Build();
if (args.Contains("--init-demo"))
{
    if (!app.Environment.IsDevelopment() ||
        new Microsoft.Data.SqlClient.SqlConnectionStringBuilder(connection).InitialCatalog != "220378")
        throw new InvalidOperationException("Demo zahtijeva Development i bazu 220378.");
    using var scope = app.Services.CreateScope();
    var db = scope.ServiceProvider.GetRequiredService<SportlyContext>();
    await db.Database.MigrateAsync();
    await using var tx = await db.Database.BeginTransactionAsync(System.Data.IsolationLevel.Serializable);
    await DemoData.PopulateEmptyAsync(db, DateTime.UtcNow);
    await tx.CommitAsync();
    Console.WriteLine($"Tereni: {await db.Courts.CountAsync()}, termini: {await db.TimeSlots.CountAsync()}");
    return;
}
app.UseStaticFiles();
app.MapGet("/health", async (SportlyContext db) =>
    await db.Database.CanConnectAsync() ? Results.Ok() : Results.StatusCode(503));
await app.RunAsync();
