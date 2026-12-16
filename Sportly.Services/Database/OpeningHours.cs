namespace Sportly.Services.Database;

public sealed class OpeningHours
{
    public int Id { get; set; }
    public int CourtId { get; set; }
    public int IsoDay { get; set; }
    public int StartMinute { get; set; }
    public int EndMinute { get; set; }
}
