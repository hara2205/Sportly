using Microsoft.Extensions.Hosting;

var builder = Host.CreateApplicationBuilder(args);
// RabbitMQ consumers will be registered with the messaging module.
await builder.Build().RunAsync();
