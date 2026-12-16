namespace Sportly.Services.Database;

public sealed class PaymentMethod
{
    public int Id { get; set; }
    public required string Code { get; set; }
    public required string Name { get; set; }
}
