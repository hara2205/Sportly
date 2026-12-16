namespace Sportly.Services.Database;

public sealed class FavoriteSport
{
    public int Id { get; set; }
    public int UserId { get; set; }
    public int SportId { get; set; }
}
