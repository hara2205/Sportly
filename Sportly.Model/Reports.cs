using System.ComponentModel.DataAnnotations;

namespace Sportly.Model;

public sealed class ReportSearch : IValidatableObject
{
    [Required] public DateOnly? From { get; set; }
    [Required] public DateOnly? Through { get; set; }
    [Range(1, int.MaxValue)] public int? CenterId { get; set; }

    public IEnumerable<ValidationResult> Validate(ValidationContext context)
    {
        if (From > Through || From == DateOnly.MinValue || Through == DateOnly.MaxValue)
            yield return new ValidationResult("Provjerite početni i završni datum.");
    }
}

public record DashboardDto(decimal Gross, decimal Refunded, decimal Net, int BookingCount,
    int Offered, int Occupied, decimal? OccupancyPercent, double? AverageRating, int ReviewCount);
