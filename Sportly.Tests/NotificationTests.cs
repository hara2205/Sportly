using Microsoft.Extensions.DependencyInjection;
using Sportly.Model;
using Sportly.Services;
using System.Net.Http.Json;
using Xunit;
using static System.Net.HttpStatusCode;

namespace Sportly.Tests;

public sealed partial class ApiTests
{
    [Fact]
    public async Task OnlyRecipientCanSeeAndReadRejection()
    {
        var booking = await Reserve(await PrepareSlot());
        await Login("desktop","test");
        Assert.Equal(OK,(await client.PostAsJsonAsync($"{BookingsUrl}/{booking.Id}/reject",new { reason="Popravka" })).StatusCode);
        const string path = "/api/Notifications";
        Assert.Equal(0,await client.GetFromJsonAsync<int>(path+"/unread-count"));
        await Login();
        var result = await client.GetFromJsonAsync<PageResult<NotificationDto>>(path+"?read=false&query=Popravka");
        var item = Assert.Single(result!.Items);
        Assert.Equal(booking.Id,item.BookingId);
        var url = $"{path}/{item.Id}/read";
        await Login("desktop","test");
        Assert.Equal(NotFound,(await client.PutAsync(url,null)).StatusCode);
        await Login();
        Assert.Equal(2,await client.GetFromJsonAsync<int>(path+"/unread-count"));
        Assert.Equal(NoContent,(await client.PutAsync(url,null)).StatusCode);
        Assert.Equal(NoContent,(await client.PutAsync(url,null)).StatusCode);
        Assert.Equal(1,await client.GetFromJsonAsync<int>(path+"/unread-count"));
    }

    [Fact]
    public async Task ReminderIsCreatedOnceInLastHour()
    {
        var booking = await Reserve(await PrepareSlot());
        await Login("desktop","test");
        Assert.Equal(OK,(await client.PostAsync($"{BookingsUrl}/{booking.Id}/confirm",null)).StatusCode);
        using var scope = app.Services.CreateScope();
        var job = scope.ServiceProvider.GetRequiredService<BookingReminders>();
        Assert.Equal(0,await job.RunAsync(default));
        Clock.Now = new DateTimeOffset(booking.StartUtc.AddMinutes(-45));
        Assert.Equal(1,await job.RunAsync(default));
        Assert.Equal(0,await job.RunAsync(default));
    }
}
