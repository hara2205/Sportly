namespace Sportly.Services.Database;

public sealed class Rate
{
    public int Id { get; set; }
    public int CourtId { get; set; }
    public int IsoDay { get; set; }
    public int StartMinute { get; set; }
    public int EndMinute { get; set; }
    public DateOnly ValidFrom { get; set; }
    public DateOnly? ValidUntil { get; set; }
    public decimal HourlyPrice { get; set; }
}
