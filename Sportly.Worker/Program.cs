using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Hosting;
using Sportly.Common.Services;
using Sportly.Worker;

var builder = Host.CreateApplicationBuilder(args);
var broker = builder.Configuration.GetSection("RabbitMQ").Get<BrokerOptions>();
if (broker?.Enabled != true) throw new InvalidOperationException("Postaviti RabbitMQ__Host i podatke za prijavu.");
builder.Services.AddSingleton(broker);
builder.Services.AddHostedService<MailConsumer>();
await builder.Build().RunAsync();
