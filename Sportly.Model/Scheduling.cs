using System.ComponentModel.DataAnnotations;

namespace Sportly.Model;

public sealed class HourBand
{
    [Range(0,23)] public required int FromHour { get; set; }
    [Range(1,24)] public required int ToHour { get; set; }
    [Range(typeof(decimal), "0.01", "99999999.99")] public required decimal HourlyPrice { get; set; }
}

public sealed class DayPlan
{
    [Required, MaxLength(24)] public required HourBand[] Bands { get; set; }
}

public sealed class GenerateSlots
{
    public required DateOnly From { get; set; }
    public required DateOnly Through { get; set; }
}

public sealed class SlotChange { public required bool Enabled { get; set; } }
public sealed class CalendarSearch : BaseSearchObject
{
    [Required] public DateOnly? Date { get; set; }
}
public sealed class ScheduleSearch : BaseSearchObject
{
    [Range(1,7)] public int? IsoDay { get; set; }
    public DateOnly? On { get; set; }
}

public record RateDto(int Id, int IsoDay, int FromHour, int ToHour, decimal HourlyPrice,
    DateOnly ValidFrom, DateOnly? ValidUntil);
public record HoursDto(int IsoDay, int FromHour, int ToHour);
public record PlanResult(DateOnly EffectiveFrom, int Bands, int DisabledSlots);
public record GenerationResult(int Created, int Existing);
public record TimeSlotDto(int Id, DateTime StartUtc, DateTime EndUtc, DateTimeOffset LocalStart,
    decimal HourlyPrice, bool Enabled, string Status);
