namespace Sportly.Services.Database;

public sealed class Center
{
    public int Id { get; set; }
    public int CityId { get; set; }
    public required string Name { get; set; }
    public required string Address { get; set; }
    public bool Active { get; set; }
}
