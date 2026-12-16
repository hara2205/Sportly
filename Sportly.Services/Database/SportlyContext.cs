using Microsoft.EntityFrameworkCore;

namespace Sportly.Services.Database;

public sealed class SportlyContext(DbContextOptions<SportlyContext> options) : DbContext(options)
{
    public DbSet<City> Cities => Set<City>();
    public DbSet<Sport> Sports => Set<Sport>();
    public DbSet<Amenity> Amenities => Set<Amenity>();
    public DbSet<Role> Roles => Set<Role>();
    public DbSet<BookingStatus> BookingStatuses => Set<BookingStatus>();
    public DbSet<PaymentMethod> PaymentMethods => Set<PaymentMethod>();
    public DbSet<PaymentStatus> PaymentStatuses => Set<PaymentStatus>();
    public DbSet<RefundStatus> RefundStatuses => Set<RefundStatus>();
    public DbSet<User> Users => Set<User>();
    public DbSet<ResetToken> ResetTokens => Set<ResetToken>();
    public DbSet<Center> Centers => Set<Center>();
    public DbSet<Court> Courts => Set<Court>();
    public DbSet<CourtPhoto> CourtPhotos => Set<CourtPhoto>();
    public DbSet<CourtAmenity> CourtAmenities => Set<CourtAmenity>();
    public DbSet<OpeningHours> OpeningHours => Set<OpeningHours>();
    public DbSet<Rate> Rates => Set<Rate>();
    public DbSet<TimeSlot> TimeSlots => Set<TimeSlot>();
    public DbSet<Booking> Bookings => Set<Booking>();
    public DbSet<BookingEvent> BookingEvents => Set<BookingEvent>();
    public DbSet<Payment> Payments => Set<Payment>();
    public DbSet<Refund> Refunds => Set<Refund>();
    public DbSet<Review> Reviews => Set<Review>();
    public DbSet<FavoriteSport> FavoriteSports => Set<FavoriteSport>();
    public DbSet<SearchEntry> SearchEntries => Set<SearchEntry>();
    public DbSet<Notification> Notifications => Set<Notification>();
    public DbSet<OutboxMessage> OutboxMessages => Set<OutboxMessage>();

    protected override void OnModelCreating(ModelBuilder model)
    {
        model.Entity<BookingStatus>().HasData(
            new BookingStatus { Id = 1, Code = "Pending", Name = "Na čekanju" },
            new BookingStatus { Id = 2, Code = "Confirmed", Name = "Potvrđena" },
            new BookingStatus { Id = 3, Code = "Completed", Name = "Završena" },
            new BookingStatus { Id = 4, Code = "Cancelled", Name = "Otkazana" });
        model.Entity<PaymentMethod>().HasData(
            new PaymentMethod { Id = 1, Code = "PayPal", Name = "PayPal" },
            new PaymentMethod { Id = 2, Code = "Cash", Name = "Gotovina" });
        model.Entity<PaymentStatus>().HasData(
            new PaymentStatus { Id = 1, Code = "Pending", Name = "U obradi" },
            new PaymentStatus { Id = 2, Code = "Paid", Name = "Naplaćeno" },
            new PaymentStatus { Id = 3, Code = "Failed", Name = "Neuspjelo" },
            new PaymentStatus { Id = 4, Code = "Voided", Name = "Stornirano" });
        model.Entity<RefundStatus>().HasData(
            new RefundStatus { Id = 1, Code = "Pending", Name = "U obradi" },
            new RefundStatus { Id = 2, Code = "Refunded", Name = "Vraćeno" },
            new RefundStatus { Id = 3, Code = "Failed", Name = "Neuspjelo" });

        model.Entity<City>(e =>
        {
            e.ToTable("City");
            e.Property(x => x.Name).HasMaxLength(100);
            e.HasIndex(x => x.Name).IsUnique();
        });

        model.Entity<Sport>(e =>
        {
            e.ToTable("Sport");
            e.Property(x => x.Name).HasMaxLength(80);
            e.HasIndex(x => x.Name).IsUnique();
        });

        model.Entity<Amenity>(e =>
        {
            e.ToTable("Amenity");
            e.Property(x => x.Name).HasMaxLength(80);
            e.HasIndex(x => x.Name).IsUnique();
        });

        model.Entity<Role>(e =>
        {
            e.ToTable("Role");
            e.Property(x => x.Name).HasMaxLength(50);
            e.HasIndex(x => x.Name).IsUnique();
        });

        model.Entity<BookingStatus>(e =>
        {
            e.ToTable("BookingStatus");
            e.Property(x => x.Code).HasMaxLength(24);
            e.Property(x => x.Name).HasMaxLength(60);
            e.Property(x => x.Id).ValueGeneratedNever();
            e.HasIndex(x => x.Code).IsUnique();
            e.HasIndex(x => x.Name).IsUnique();
        });

        model.Entity<PaymentMethod>(e =>
        {
            e.ToTable("PaymentMethod");
            e.Property(x => x.Code).HasMaxLength(24);
            e.Property(x => x.Name).HasMaxLength(60);
            e.Property(x => x.Id).ValueGeneratedNever();
            e.HasIndex(x => x.Code).IsUnique();
            e.HasIndex(x => x.Name).IsUnique();
        });

        model.Entity<PaymentStatus>(e =>
        {
            e.ToTable("PaymentStatus");
            e.Property(x => x.Code).HasMaxLength(24);
            e.Property(x => x.Name).HasMaxLength(60);
            e.Property(x => x.Id).ValueGeneratedNever();
            e.HasIndex(x => x.Code).IsUnique();
            e.HasIndex(x => x.Name).IsUnique();
        });

        model.Entity<RefundStatus>(e =>
        {
            e.ToTable("RefundStatus");
            e.Property(x => x.Code).HasMaxLength(24);
            e.Property(x => x.Name).HasMaxLength(60);
            e.Property(x => x.Id).ValueGeneratedNever();
            e.HasIndex(x => x.Code).IsUnique();
            e.HasIndex(x => x.Name).IsUnique();
        });

        model.Entity<User>(e =>
        {
            e.ToTable("User");
            e.Property(x => x.SecurityStamp).IsConcurrencyToken().HasDefaultValueSql("NEWID()");
            e.HasOne<Role>().WithMany().HasForeignKey(x => x.RoleId).OnDelete(DeleteBehavior.NoAction);
            e.Property(x => x.Username).HasMaxLength(60);
            e.Property(x => x.Email).HasMaxLength(254);
            e.Property(x => x.PasswordHash).HasMaxLength(512);
            e.Property(x => x.FirstName).HasMaxLength(80);
            e.Property(x => x.LastName).HasMaxLength(80);
            e.Property(x => x.PhotoPath).HasMaxLength(400);
            e.Property(x => x.MinPrice).HasPrecision(12, 2);
            e.Property(x => x.MaxPrice).HasPrecision(12, 2);
            e.ToTable(t => t.HasCheckConstraint("CK_User", "(MinPrice IS NULL OR MinPrice >= 0) AND (MaxPrice IS NULL OR MaxPrice >= 0) AND (MinPrice IS NULL OR MaxPrice IS NULL OR MinPrice <= MaxPrice)"));
            e.HasIndex(x => x.Username).IsUnique();
            e.HasIndex(x => x.Email).IsUnique();
        });

        model.Entity<ResetToken>(e =>
        {
            e.ToTable("ResetToken");
            e.Property(x => x.UsedUtc).IsConcurrencyToken();
            e.HasOne<User>().WithMany().HasForeignKey(x => x.UserId).OnDelete(DeleteBehavior.NoAction);
            e.Property(x => x.TokenHash).HasMaxLength(128);
            e.HasIndex(x => x.TokenHash).IsUnique();
        });

        model.Entity<Center>(e =>
        {
            e.ToTable("Center");
            e.HasOne<City>().WithMany().HasForeignKey(x => x.CityId).OnDelete(DeleteBehavior.NoAction);
            e.Property(x => x.Name).HasMaxLength(150);
            e.Property(x => x.Address).HasMaxLength(200);
        });

        model.Entity<Court>(e =>
        {
            e.ToTable("Court");
            e.HasOne<Center>().WithMany().HasForeignKey(x => x.CenterId).OnDelete(DeleteBehavior.NoAction);
            e.HasOne<Sport>().WithMany().HasForeignKey(x => x.SportId).OnDelete(DeleteBehavior.NoAction);
            e.Property(x => x.Name).HasMaxLength(120);
            e.Property(x => x.Description).HasMaxLength(2000);
            e.Property(x => x.Version).IsRowVersion();
            e.HasIndex(x => new { x.CenterId, x.Name }).IsUnique();
            e.HasIndex(x => new { x.SportId, x.Name });
        });

        model.Entity<CourtPhoto>(e =>
        {
            e.ToTable("CourtPhoto");
            e.HasOne<Court>().WithMany().HasForeignKey(x => x.CourtId).OnDelete(DeleteBehavior.NoAction);
            e.Property(x => x.Path).HasMaxLength(400);
            e.Property(x => x.ThumbnailPath).HasMaxLength(400);
            e.HasIndex(x => x.CourtId).IsUnique().HasFilter("[IsPrimary] = 1");
        });

        model.Entity<CourtAmenity>(e =>
        {
            e.ToTable("CourtAmenity");
            e.HasOne<Court>().WithMany().HasForeignKey(x => x.CourtId).OnDelete(DeleteBehavior.NoAction);
            e.HasOne<Amenity>().WithMany().HasForeignKey(x => x.AmenityId).OnDelete(DeleteBehavior.NoAction);
            e.HasIndex(x => new { x.CourtId, x.AmenityId }).IsUnique();
        });

        model.Entity<OpeningHours>(e =>
        {
            e.ToTable("OpeningHours");
            e.HasOne<Court>().WithMany().HasForeignKey(x => x.CourtId).OnDelete(DeleteBehavior.NoAction);
            e.ToTable(t => t.HasCheckConstraint("CK_OpeningHours", "IsoDay BETWEEN 1 AND 7 AND StartMinute>=0 AND EndMinute<=1440 AND StartMinute<EndMinute AND StartMinute%60=0 AND EndMinute%60=0"));
            e.HasIndex(x => new { x.CourtId, x.IsoDay, x.StartMinute }).IsUnique();
        });

        model.Entity<Rate>(e =>
        {
            e.ToTable("Rate");
            e.HasOne<Court>().WithMany().HasForeignKey(x => x.CourtId).OnDelete(DeleteBehavior.NoAction);
            e.Property(x => x.HourlyPrice).HasPrecision(12, 2);
            e.ToTable(t => t.HasCheckConstraint("CK_Rate", "IsoDay BETWEEN 1 AND 7 AND StartMinute>=0 AND EndMinute<=1440 AND StartMinute<EndMinute AND StartMinute%60=0 AND EndMinute%60=0 AND HourlyPrice>0 AND (ValidUntil IS NULL OR ValidUntil>ValidFrom)"));
            e.HasIndex(x => new { x.CourtId, x.IsoDay, x.ValidFrom, x.StartMinute }).IsUnique();
        });

        model.Entity<TimeSlot>(e =>
        {
            e.ToTable("TimeSlot");
            e.HasOne<Court>().WithMany().HasForeignKey(x => x.CourtId).OnDelete(DeleteBehavior.NoAction);
            e.HasOne<Rate>().WithMany().HasForeignKey(x => new { x.RateId, x.CourtId }).HasPrincipalKey(x => new { x.Id, x.CourtId }).OnDelete(DeleteBehavior.NoAction);
            e.Property(x => x.Version).IsRowVersion();
            e.ToTable(t => t.HasCheckConstraint("CK_TimeSlot", "DATEPART(minute,StartUtc)=0 AND DATEPART(second,StartUtc)=0 AND DATEPART(nanosecond,StartUtc)=0"));
            e.HasIndex(x => new { x.CourtId, x.StartUtc }).IsUnique();
        });

        model.Entity<Booking>(e =>
        {
            e.ToTable("Booking");
            e.HasOne<User>().WithMany().HasForeignKey(x => x.UserId).OnDelete(DeleteBehavior.NoAction);
            e.HasOne<TimeSlot>().WithMany().HasForeignKey(x => x.TimeSlotId).OnDelete(DeleteBehavior.NoAction);
            e.HasOne<BookingStatus>().WithMany().HasForeignKey(x => x.StatusId).OnDelete(DeleteBehavior.NoAction);
            e.HasOne<PaymentMethod>().WithMany().HasForeignKey(x => x.MethodId).OnDelete(DeleteBehavior.NoAction);
            e.Property(x => x.QuotedAmount).HasPrecision(12, 2);
            e.Property(x => x.Version).IsRowVersion();
            e.ToTable(t => t.HasCheckConstraint("CK_Booking", "QuotedAmount > 0 AND (HoldUntilUtc IS NULL OR HoldUntilUtc > CreatedUtc) AND (StatusId <> 1 OR MethodId <> 1 OR HoldUntilUtc IS NOT NULL)"));
            e.HasIndex(x => x.TimeSlotId).IsUnique().HasFilter("[StatusId] IN (1,2,3)");
            e.HasIndex(x => new { x.UserId, x.CreatedUtc });
            e.HasIndex(x => new { x.StatusId, x.HoldUntilUtc });
        });

        model.Entity<BookingEvent>(e =>
        {
            e.ToTable("BookingEvent");
            e.HasOne<Booking>().WithMany().HasForeignKey(x => x.BookingId).OnDelete(DeleteBehavior.NoAction);
            e.HasOne<BookingStatus>().WithMany().HasForeignKey(x => x.FromStatusId).OnDelete(DeleteBehavior.NoAction);
            e.HasOne<BookingStatus>().WithMany().HasForeignKey(x => x.ToStatusId).OnDelete(DeleteBehavior.NoAction);
            e.HasOne<User>().WithMany().HasForeignKey(x => x.ActorId).OnDelete(DeleteBehavior.NoAction);
            e.Property(x => x.Description).HasMaxLength(500);
            e.Property(x => x.Reason).HasMaxLength(500);
            e.ToTable(t => t.HasCheckConstraint("CK_BookingEvent", "IsRejection=0 OR (ActorId IS NOT NULL AND FromStatusId IS NOT NULL AND FromStatusId=1 AND ToStatusId=4 AND Reason IS NOT NULL AND LEN(TRIM(Reason))>0)"));
            e.HasIndex(x => new { x.BookingId, x.AtUtc });
        });

        model.Entity<Payment>(e =>
        {
            e.ToTable("Payment");
            e.Property(x => x.RequestKey).HasDefaultValueSql("NEWID()");
            e.HasIndex(x => x.RequestKey).IsUnique();
            e.HasIndex(x => x.NextCheckUtc);
            e.HasOne<Booking>().WithMany().HasForeignKey(x => x.BookingId).OnDelete(DeleteBehavior.NoAction);
            e.HasOne<PaymentStatus>().WithMany().HasForeignKey(x => x.StatusId).OnDelete(DeleteBehavior.NoAction);
            e.Property(x => x.OrderId).HasMaxLength(128);
            e.Property(x => x.TransactionId).HasMaxLength(128);
            e.Property(x => x.Amount).HasPrecision(12, 2);
            e.HasOne<User>().WithMany().HasForeignKey(x => x.RecordedById).OnDelete(DeleteBehavior.NoAction);
            e.Property(x => x.Version).IsRowVersion();
            e.ToTable(t => t.HasCheckConstraint("CK_Payment", "Amount>0 AND ((StatusId=2 AND PaidUtc IS NOT NULL AND PaidUtc>=CreatedUtc) OR (StatusId<>2 AND PaidUtc IS NULL))"));
            e.HasIndex(x => x.BookingId).IsUnique().HasFilter("[StatusId] IN (1,2)");
            e.HasIndex(x => x.OrderId).IsUnique();
            e.HasIndex(x => x.TransactionId).IsUnique();
            e.HasIndex(x => x.PaidUtc);
        });

        model.Entity<Refund>(e =>
        {
            e.ToTable("Refund");
            e.HasIndex(x => x.NextCheckUtc);
            e.HasOne<Payment>().WithOne().HasForeignKey<Refund>(x => x.PaymentId).OnDelete(DeleteBehavior.NoAction);
            e.HasOne<RefundStatus>().WithMany().HasForeignKey(x => x.StatusId).OnDelete(DeleteBehavior.NoAction);
            e.HasOne<User>().WithMany().HasForeignKey(x => x.RequestedById).OnDelete(DeleteBehavior.NoAction);
            e.Property(x => x.ProviderRefundId).HasMaxLength(128);
            e.Property(x => x.Amount).HasPrecision(12, 2);
            e.Property(x => x.Reason).HasMaxLength(500);
            e.Property(x => x.Version).IsRowVersion();
            e.ToTable(t => t.HasCheckConstraint("CK_Refund", "Amount>0 AND ((StatusId=2 AND RefundedUtc IS NOT NULL AND RefundedUtc>=RequestedUtc) OR (StatusId<>2 AND RefundedUtc IS NULL))"));
            e.HasIndex(x => x.PaymentId).IsUnique();
            e.HasIndex(x => x.RequestKey).IsUnique();
            e.HasIndex(x => x.ProviderRefundId).IsUnique();
            e.HasIndex(x => x.RefundedUtc);
        });

        model.Entity<Review>(e =>
        {
            e.ToTable("Review");
            e.HasOne<Booking>().WithOne().HasForeignKey<Review>(x => x.BookingId).OnDelete(DeleteBehavior.NoAction);
            e.Property(x => x.Body).HasMaxLength(1500);
            e.ToTable(t => t.HasCheckConstraint("CK_Review", "Rating BETWEEN 1 AND 5"));
            e.HasIndex(x => x.BookingId).IsUnique();
        });

        model.Entity<FavoriteSport>(e =>
        {
            e.ToTable("FavoriteSport");
            e.HasOne<User>().WithMany().HasForeignKey(x => x.UserId).OnDelete(DeleteBehavior.NoAction);
            e.HasOne<Sport>().WithMany().HasForeignKey(x => x.SportId).OnDelete(DeleteBehavior.NoAction);
            e.HasIndex(x => new { x.UserId, x.SportId }).IsUnique();
        });

        model.Entity<SearchEntry>(e =>
        {
            e.ToTable("SearchEntry");
            e.HasOne<User>().WithMany().HasForeignKey(x => x.UserId).OnDelete(DeleteBehavior.NoAction);
            e.Property(x => x.Query).HasMaxLength(150);
            e.HasOne<City>().WithMany().HasForeignKey(x => x.CityId).OnDelete(DeleteBehavior.NoAction);
            e.HasOne<Sport>().WithMany().HasForeignKey(x => x.SportId).OnDelete(DeleteBehavior.NoAction);
            e.Property(x => x.MaxPrice).HasPrecision(12, 2);
            e.Property(x => x.MinRating).HasPrecision(12, 2);
            e.ToTable(t => t.HasCheckConstraint("CK_SearchEntry", "(MaxPrice IS NULL OR MaxPrice >= 0) AND (MinRating IS NULL OR MinRating BETWEEN 1 AND 5)"));
            e.HasIndex(x => new { x.UserId, x.CreatedUtc });
        });

        model.Entity<Notification>(e =>
        {
            e.ToTable("Notification");
            e.HasOne<User>().WithMany().HasForeignKey(x => x.UserId).OnDelete(DeleteBehavior.NoAction);
            e.HasOne<Booking>().WithMany().HasForeignKey(x => x.BookingId).OnDelete(DeleteBehavior.NoAction);
            e.Property(x => x.Title).HasMaxLength(160);
            e.Property(x => x.Body).HasMaxLength(1500);
            e.HasIndex(x => x.MessageKey).IsUnique();
            e.HasIndex(x => new { x.UserId, x.ReadUtc, x.CreatedUtc });
        });

        model.Entity<OutboxMessage>(e =>
        {
            e.ToTable("OutboxMessage");
            e.HasOne<Booking>().WithMany().HasForeignKey(x => x.BookingId).OnDelete(DeleteBehavior.NoAction);
            e.Property(x => x.EventType).HasMaxLength(80);
            e.Property(x => x.Payload).HasMaxLength(4000);
            e.Property(x => x.LastError).HasMaxLength(500);
            e.Property(x => x.Version).IsRowVersion();
            e.ToTable(t => t.HasCheckConstraint("CK_OutboxMessage", "Attempts>=0"));
            e.HasIndex(x => x.MessageKey).IsUnique();
            e.HasIndex(x => new { x.PublishedUtc, x.AvailableUtc });
        });

    }
}
