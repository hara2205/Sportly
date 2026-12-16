using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Sportly.Model;
using Sportly.Services.Payments;

namespace Sportly.WebAPI.Controllers;

[ApiController, Authorize(Roles = Roles.Client + "," + Roles.Admin)]
[Route("api/Bookings/{id:int}/payment")]
public sealed class PaymentsController(PaymentService service) : ControllerBase
{
    [HttpPost("paypal/order"), Authorize(Roles = Roles.Client)]
    public Task<CheckoutDto> Order(int id, CancellationToken ct) => service.CheckoutAsync(id,ct);

    [HttpPost("paypal/capture"), Authorize(Roles = Roles.Client)]
    public Task<SettlementDto> Capture(int id, CancellationToken ct) => service.CaptureAsync(id,ct);

    [HttpGet]
    public Task<SettlementDto> Status(int id, CancellationToken ct) => service.StatusAsync(id,ct);

    [HttpPost("paypal/refund"), Authorize(Roles = Roles.Admin)]
    public Task<SettlementDto> Refund(int id, CancellationToken ct) => service.ProcessRefundAsync(id,false,ct);

    [HttpPost("cash/refund"), Authorize(Roles = Roles.Admin)]
    public Task<SettlementDto> CashRefund(int id, CancellationToken ct) => service.ProcessRefundAsync(id,true,ct);
}
