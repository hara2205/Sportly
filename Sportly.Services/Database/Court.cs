namespace Sportly.Services.Database;

public sealed class Court
{
    public int Id { get; set; }
    public int CenterId { get; set; }
    public int SportId { get; set; }
    public required string Name { get; set; }
    public required string Description { get; set; }
    public bool Active { get; set; }
    public byte[] Version { get; set; } = [];
}
