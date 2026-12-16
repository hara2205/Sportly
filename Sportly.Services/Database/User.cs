namespace Sportly.Services.Database;

public sealed class User
{
    public int Id { get; set; }
    public Guid SecurityStamp { get; set; } = Guid.NewGuid();
    public int RoleId { get; set; }
    public required string Username { get; set; }
    public required string Email { get; set; }
    public required string PasswordHash { get; set; }
    public required string FirstName { get; set; }
    public required string LastName { get; set; }
    public string? PhotoPath { get; set; }
    public bool Active { get; set; }
    public decimal? MinPrice { get; set; }
    public decimal? MaxPrice { get; set; }
}
