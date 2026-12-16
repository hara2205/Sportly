using Microsoft.EntityFrameworkCore;
using Sportly.Services.Database;
using Sportly.WebAPI;

DotNetEnv.Env.NoClobber().Load();
var builder = WebApplication.CreateBuilder(args);
var connection = builder.Configuration.GetConnectionString("Sportly")
    ?? throw new InvalidOperationException("Postavi ConnectionStrings__Sportly u Sportly.WebAPI/.env.");
builder.Services.AddDbContext<SportlyContext>(o => o.UseSqlServer(connection));
if (!args.Contains("--init-demo")) builder.AddSportlyApi();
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
    app.Logger.LogInformation("Tereni: {Courts}, termini: {Slots}", await db.Courts.CountAsync(), await db.TimeSlots.CountAsync());
    return;
}
app.UseMiddleware<ApiErrors>();
app.UseRouting();
app.UseCors();
app.UseRateLimiter();
app.UseAuthentication();
app.UseAuthorization();
if (app.Environment.IsDevelopment())
{
    app.MapSandboxReturns();
    app.UseSwagger();
    app.UseSwaggerUI();
}
app.MapControllers();
app.MapGet("/health", async (SportlyContext db) =>
    await db.Database.CanConnectAsync() ? Results.Ok() : Results.StatusCode(503)).RequireAuthorization();
await app.RunAsync();

public partial class Program { }
