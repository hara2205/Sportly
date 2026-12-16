# Sportly · 220378

```mermaid
erDiagram
    City {
        int Id PK
        string Name
    }
    Sport {
        int Id PK
        string Name
    }
    Amenity {
        int Id PK
        string Name
    }
    Role {
        int Id PK
        string Name
    }
    BookingStatus {
        int Id PK
        string Code
        string Name
    }
    PaymentMethod {
        int Id PK
        string Code
        string Name
    }
    PaymentStatus {
        int Id PK
        string Code
        string Name
    }
    RefundStatus {
        int Id PK
        string Code
        string Name
    }
    User {
        int Id PK
        int RoleId FK
        string Username
        string Email
        Guid SecurityStamp
        string PasswordHash
        string FirstName
        string LastName
        string PhotoPath
        bool Active
        decimal MinPrice
        decimal MaxPrice
    }
    ResetToken {
        int Id PK
        int UserId FK
        string TokenHash
        DateTime ExpiresUtc
        DateTime UsedUtc
    }
    Center {
        int Id PK
        int CityId FK
        string Name
        string Address
        bool Active
    }
    Court {
        int Id PK
        int CenterId FK
        int SportId FK
        string Name
        string Description
        bool Active
        byteArray Version
    }
    CourtPhoto {
        int Id PK
        int CourtId FK
        string Path
        string ThumbnailPath
        bool IsPrimary
    }
    CourtAmenity {
        int Id PK
        int CourtId FK
        int AmenityId FK
    }
    OpeningHours {
        int Id PK
        int CourtId FK
        int IsoDay
        int StartMinute
        int EndMinute
    }
    Rate {
        int Id PK
        int CourtId FK
        int IsoDay
        int StartMinute
        int EndMinute
        DateOnly ValidFrom
        DateOnly ValidUntil
        decimal HourlyPrice
    }
    TimeSlot {
        int Id PK
        int CourtId FK
        int RateId FK
        DateTime StartUtc
        bool Enabled
        byteArray Version
    }
    Booking {
        int Id PK
        int UserId FK
        int TimeSlotId FK
        int StatusId FK
        int MethodId FK
        DateTime CreatedUtc
        DateTime HoldUntilUtc
        decimal QuotedAmount
        byteArray Version
    }
    BookingEvent {
        int Id PK
        int BookingId FK
        int FromStatusId FK
        int ToStatusId FK
        int ActorId FK
        DateTime AtUtc
        string Description
        bool IsRejection
        string Reason
    }
    Payment {
        Guid RequestKey
        DateTime NextCheckUtc
        int Id PK
        int BookingId FK
        int StatusId FK
        string OrderId
        string TransactionId
        decimal Amount
        DateTime CreatedUtc
        DateTime PaidUtc
        int RecordedById FK
        byteArray Version
    }
    Refund {
        DateTime NextCheckUtc
        int Id PK
        int PaymentId FK
        int StatusId FK
        int RequestedById FK
        bool IsAutomatic
        Guid RequestKey
        string ProviderRefundId
        decimal Amount
        string Reason
        DateTime RequestedUtc
        DateTime RefundedUtc
        byteArray Version
    }
    Review {
        int Id PK
        int BookingId FK
        int Rating
        string Body
        DateTime CreatedUtc
    }
    FavoriteSport {
        int Id PK
        int UserId FK
        int SportId FK
    }
    SearchEntry {
        int Id PK
        int UserId FK
        string Query
        int CityId FK
        int SportId FK
        decimal MaxPrice
        decimal MinRating
        DateTime CreatedUtc
    }
    Notification {
        int Id PK
        int UserId FK
        int BookingId FK
        string Title
        string Body
        DateTime CreatedUtc
        DateTime ReadUtc
        Guid MessageKey
    }
    OutboxMessage {
        int Id PK
        int BookingId FK
        Guid MessageKey
        string EventType
        string Payload
        DateTime CreatedUtc
        DateTime AvailableUtc
        DateTime PublishedUtc
        int Attempts
        string LastError
        byteArray Version
    }
    Role ||--o{ User : RoleId
    User ||--o{ ResetToken : UserId
    City ||--o{ Center : CityId
    Center ||--o{ Court : CenterId
    Sport ||--o{ Court : SportId
    Court ||--o{ CourtPhoto : CourtId
    Court ||--o{ CourtAmenity : CourtId
    Amenity ||--o{ CourtAmenity : AmenityId
    Court ||--o{ OpeningHours : CourtId
    Court ||--o{ Rate : CourtId
    Court ||--o{ TimeSlot : CourtId
    Rate ||--o{ TimeSlot : RateId
    User ||--o{ Booking : UserId
    TimeSlot ||--o{ Booking : TimeSlotId
    BookingStatus ||--o{ Booking : StatusId
    PaymentMethod ||--o{ Booking : MethodId
    Booking ||--o{ BookingEvent : BookingId
    BookingStatus |o--o{ BookingEvent : FromStatusId
    BookingStatus ||--o{ BookingEvent : ToStatusId
    User |o--o{ BookingEvent : ActorId
    Booking ||--o{ Payment : BookingId
    PaymentStatus ||--o{ Payment : StatusId
    User |o--o{ Payment : RecordedById
    Payment ||--o| Refund : PaymentId
    RefundStatus ||--o{ Refund : StatusId
    User |o--o{ Refund : RequestedById
    Booking ||--o| Review : BookingId
    User ||--o{ FavoriteSport : UserId
    Sport ||--o{ FavoriteSport : SportId
    User ||--o{ SearchEntry : UserId
    City |o--o{ SearchEntry : CityId
    Sport |o--o{ SearchEntry : SportId
    User ||--o{ Notification : UserId
    Booking ||--o{ Notification : BookingId
    Booking ||--o{ OutboxMessage : BookingId
```
