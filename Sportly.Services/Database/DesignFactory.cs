using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Design;

namespace Sportly.Services.Database;

public sealed class DesignFactory : IDesignTimeDbContextFactory<SportlyContext>
{
    public SportlyContext CreateDbContext(string[] args)
    {
        var connection = Environment.GetEnvironmentVariable("ConnectionStrings__Sportly")
            ?? @"Server=(localdb)\MSSQLLocalDB;Database=220378;Integrated Security=True";
        return new SportlyContext(new DbContextOptionsBuilder<SportlyContext>()
            .UseSqlServer(connection).Options);
    }
}
