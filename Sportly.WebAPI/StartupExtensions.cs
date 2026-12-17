using Sportly.Common.Services;
using System.Threading.RateLimiting;
using Microsoft.AspNetCore.Authentication;
using Microsoft.AspNetCore.Authentication.JwtBearer;
using Microsoft.OpenApi.Models;
using Sportly.Services;
using Sportly.Services.Catalog;
using Sportly.Services.Payments;
using Sportly.WebAPI.Security;

namespace Sportly.WebAPI;

public static class StartupExtensions
{
    public static void AddSportlyApi(this WebApplicationBuilder builder)
    {
        var services = builder.Services;
        services.AddControllers();
        services.AddProblemDetails();
        services.AddHttpContextAccessor();
        services.AddSingleton(Mapping.Create());
        services.AddScoped(typeof(LookupService<>));
        services.AddScoped<AccountService>();
        services.AddScoped<UserService>();
        services.AddScoped<CenterService>();
        services.AddScoped<CourtService>();
        services.AddScoped<ReportService>();
        QuestPDF.Settings.License = QuestPDF.Infrastructure.LicenseType.Community;
        services.AddScoped<Sportly.Services.Recommendations.RecommendationService>();
        services.AddScoped<GalleryService>();
        services.AddScoped<ProfilePhotoService>();
        services.AddMemoryCache();
        services.AddSingleton(typeof(LookupCache<>));
        services.AddScoped<ScheduleService>();
        services.AddScoped<BookingService>();
        var sandbox = builder.Configuration.GetSection("PayPal").Get<SandboxOptions>() ?? new SandboxOptions();
        sandbox.LocalDevelopment = builder.Environment.IsDevelopment();
        services.AddSingleton(sandbox);
        services.AddHttpClient<SandboxGateway>(client => client.Timeout = TimeSpan.FromSeconds(20))
            .ConfigurePrimaryHttpMessageHandler(() => new HttpClientHandler { AllowAutoRedirect = false });
        services.AddScoped<PaymentService>();
        services.AddScoped<SettlementQueue>();
        services.AddHostedService<SettlementTimer>();
        services.AddScoped<BookingQueries>();
        services.AddScoped<BookingExpiry>();
        services.AddScoped<BookingReminders>();
        services.AddScoped<NotificationService>();
        services.AddHostedService<ReservationTimer>();
        services.AddSingleton(builder.Configuration.GetSection("RabbitMQ").Get<BrokerOptions>() ?? new BrokerOptions());
        services.AddHostedService<OutboxPublisher>();
        services.AddSingleton(TimeProvider.System);
        services.AddSingleton(new GalleryPaths(
            Path.Combine(builder.Environment.ContentRootPath, "App_Data", "courts"),
            Path.Combine(builder.Environment.ContentRootPath, "wwwroot", "demo")));
        services.AddScoped<ICurrentUser, CurrentUser>();
        services.AddSingleton<IRecoveryMail, RecoveryMail>();
        var issuer = new JwtIssuer(builder.Configuration);
        services.AddSingleton<ITokenIssuer>(issuer);
        services.AddAuthentication(JwtBearerDefaults.AuthenticationScheme)
            .AddJwtBearer(issuer.Configure)
            .AddScheme<AuthenticationSchemeOptions,RecoveryHandler>(RecoveryHandler.SchemeName, _ => { });
        services.AddAuthorization();
        var origins = builder.Configuration.GetSection("Cors:Origins").Get<string[]>() ?? [];
        services.AddCors(o => o.AddDefaultPolicy(p => p.WithOrigins(origins).AllowAnyMethod().AllowAnyHeader()));
        services.AddRateLimiter(o =>
        {
            o.RejectionStatusCode = 429;
            foreach (var (name, limit) in new[] { ("login", 20), ("recovery", 4) })
                o.AddPolicy(name, ctx => RateLimitPartition.GetFixedWindowLimiter(
                    name + ctx.Connection.RemoteIpAddress, _ => new FixedWindowRateLimiterOptions
                    { PermitLimit = limit, Window = TimeSpan.FromMinutes(1) }));
        });
        services.AddSwaggerGen(o =>
        {
            o.SwaggerDoc("v1", new OpenApiInfo { Title = "Sportly API", Version = "v1" });
            o.AddSecurityDefinition("Bearer", new OpenApiSecurityScheme
                { Type = SecuritySchemeType.Http, Scheme = "bearer", BearerFormat = "JWT" });
            o.AddSecurityDefinition("Recovery", new OpenApiSecurityScheme
                { Type = SecuritySchemeType.ApiKey, Name = RecoveryHandler.Header, In = ParameterLocation.Header });
            o.OperationFilter<SecurityRequirements>();
        });
    }
}

public sealed class SecurityRequirements : Swashbuckle.AspNetCore.SwaggerGen.IOperationFilter
{
    public void Apply(OpenApiOperation operation, Swashbuckle.AspNetCore.SwaggerGen.OperationFilterContext context)
    {
        var metadata = context.ApiDescription.ActionDescriptor.EndpointMetadata;
        if (metadata.OfType<Microsoft.AspNetCore.Authorization.IAllowAnonymous>().Any()) return;
        var scheme = metadata.OfType<Microsoft.AspNetCore.Authorization.IAuthorizeData>()
            .Any(x => x.AuthenticationSchemes == RecoveryHandler.SchemeName) ? RecoveryHandler.SchemeName : "Bearer";
        operation.Security = [new OpenApiSecurityRequirement
        {
            [new OpenApiSecurityScheme { Reference = new OpenApiReference
                { Type = ReferenceType.SecurityScheme, Id = scheme } }] = Array.Empty<string>()
        }];
    }
}
