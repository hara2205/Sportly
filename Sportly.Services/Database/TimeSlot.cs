namespace Sportly.Services.Database;

public sealed class TimeSlot
{
    public int Id { get; set; }
    public int CourtId { get; set; }
    public int RateId { get; set; }
    public DateTime StartUtc { get; set; }
    public bool Enabled { get; set; }
    public byte[] Version { get; set; } = [];
}
