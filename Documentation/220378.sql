-- Reference DDL only. Use EF migrations for deployment.
USE [220378];
GO
CREATE TABLE [Amenity] (
    [Id] int NOT NULL IDENTITY,
    [Name] nvarchar(80) NOT NULL,
    CONSTRAINT [PK_Amenity] PRIMARY KEY ([Id])
);
GO


CREATE TABLE [BookingStatus] (
    [Id] int NOT NULL,
    [Code] nvarchar(24) NOT NULL,
    [Name] nvarchar(60) NOT NULL,
    CONSTRAINT [PK_BookingStatus] PRIMARY KEY ([Id])
);
GO


CREATE TABLE [City] (
    [Id] int NOT NULL IDENTITY,
    [Name] nvarchar(100) NOT NULL,
    CONSTRAINT [PK_City] PRIMARY KEY ([Id])
);
GO


CREATE TABLE [PaymentMethod] (
    [Id] int NOT NULL,
    [Code] nvarchar(24) NOT NULL,
    [Name] nvarchar(60) NOT NULL,
    CONSTRAINT [PK_PaymentMethod] PRIMARY KEY ([Id])
);
GO


CREATE TABLE [PaymentStatus] (
    [Id] int NOT NULL,
    [Code] nvarchar(24) NOT NULL,
    [Name] nvarchar(60) NOT NULL,
    CONSTRAINT [PK_PaymentStatus] PRIMARY KEY ([Id])
);
GO


CREATE TABLE [RefundStatus] (
    [Id] int NOT NULL,
    [Code] nvarchar(24) NOT NULL,
    [Name] nvarchar(60) NOT NULL,
    CONSTRAINT [PK_RefundStatus] PRIMARY KEY ([Id])
);
GO


CREATE TABLE [Role] (
    [Id] int NOT NULL IDENTITY,
    [Name] nvarchar(50) NOT NULL,
    CONSTRAINT [PK_Role] PRIMARY KEY ([Id])
);
GO


CREATE TABLE [Sport] (
    [Id] int NOT NULL IDENTITY,
    [Name] nvarchar(80) NOT NULL,
    CONSTRAINT [PK_Sport] PRIMARY KEY ([Id])
);
GO


CREATE TABLE [Center] (
    [Id] int NOT NULL IDENTITY,
    [CityId] int NOT NULL,
    [Name] nvarchar(150) NOT NULL,
    [Address] nvarchar(200) NOT NULL,
    [Active] bit NOT NULL,
    CONSTRAINT [PK_Center] PRIMARY KEY ([Id]),
    CONSTRAINT [FK_Center_City_CityId] FOREIGN KEY ([CityId]) REFERENCES [City] ([Id])
);
GO


CREATE TABLE [User] (
    [Id] int NOT NULL IDENTITY,
    [SecurityStamp] uniqueidentifier NOT NULL DEFAULT (NEWID()),
    [RoleId] int NOT NULL,
    [Username] nvarchar(60) NOT NULL,
    [Email] nvarchar(254) NOT NULL,
    [PasswordHash] nvarchar(512) NOT NULL,
    [FirstName] nvarchar(80) NOT NULL,
    [LastName] nvarchar(80) NOT NULL,
    [PhotoPath] nvarchar(400) NULL,
    [Active] bit NOT NULL,
    [MinPrice] decimal(12,2) NULL,
    [MaxPrice] decimal(12,2) NULL,
    CONSTRAINT [PK_User] PRIMARY KEY ([Id]),
    CONSTRAINT [CK_User] CHECK ((MinPrice IS NULL OR MinPrice >= 0) AND (MaxPrice IS NULL OR MaxPrice >= 0) AND (MinPrice IS NULL OR MaxPrice IS NULL OR MinPrice <= MaxPrice)),
    CONSTRAINT [FK_User_Role_RoleId] FOREIGN KEY ([RoleId]) REFERENCES [Role] ([Id])
);
GO


CREATE TABLE [Court] (
    [Id] int NOT NULL IDENTITY,
    [CenterId] int NOT NULL,
    [SportId] int NOT NULL,
    [Name] nvarchar(120) NOT NULL,
    [Description] nvarchar(2000) NOT NULL,
    [Active] bit NOT NULL,
    [Version] rowversion NOT NULL,
    CONSTRAINT [PK_Court] PRIMARY KEY ([Id]),
    CONSTRAINT [FK_Court_Center_CenterId] FOREIGN KEY ([CenterId]) REFERENCES [Center] ([Id]),
    CONSTRAINT [FK_Court_Sport_SportId] FOREIGN KEY ([SportId]) REFERENCES [Sport] ([Id])
);
GO


CREATE TABLE [FavoriteSport] (
    [Id] int NOT NULL IDENTITY,
    [UserId] int NOT NULL,
    [SportId] int NOT NULL,
    CONSTRAINT [PK_FavoriteSport] PRIMARY KEY ([Id]),
    CONSTRAINT [FK_FavoriteSport_Sport_SportId] FOREIGN KEY ([SportId]) REFERENCES [Sport] ([Id]),
    CONSTRAINT [FK_FavoriteSport_User_UserId] FOREIGN KEY ([UserId]) REFERENCES [User] ([Id])
);
GO


CREATE TABLE [ResetToken] (
    [Id] int NOT NULL IDENTITY,
    [UserId] int NOT NULL,
    [TokenHash] nvarchar(128) NOT NULL,
    [ExpiresUtc] datetime2 NOT NULL,
    [UsedUtc] datetime2 NULL,
    CONSTRAINT [PK_ResetToken] PRIMARY KEY ([Id]),
    CONSTRAINT [FK_ResetToken_User_UserId] FOREIGN KEY ([UserId]) REFERENCES [User] ([Id])
);
GO


CREATE TABLE [SearchEntry] (
    [Id] int NOT NULL IDENTITY,
    [UserId] int NOT NULL,
    [Query] nvarchar(150) NULL,
    [CityId] int NULL,
    [SportId] int NULL,
    [MaxPrice] decimal(12,2) NULL,
    [MinRating] decimal(12,2) NULL,
    [CreatedUtc] datetime2 NOT NULL,
    CONSTRAINT [PK_SearchEntry] PRIMARY KEY ([Id]),
    CONSTRAINT [CK_SearchEntry] CHECK ((MaxPrice IS NULL OR MaxPrice >= 0) AND (MinRating IS NULL OR MinRating BETWEEN 1 AND 5)),
    CONSTRAINT [FK_SearchEntry_City_CityId] FOREIGN KEY ([CityId]) REFERENCES [City] ([Id]),
    CONSTRAINT [FK_SearchEntry_Sport_SportId] FOREIGN KEY ([SportId]) REFERENCES [Sport] ([Id]),
    CONSTRAINT [FK_SearchEntry_User_UserId] FOREIGN KEY ([UserId]) REFERENCES [User] ([Id])
);
GO


CREATE TABLE [CourtAmenity] (
    [Id] int NOT NULL IDENTITY,
    [CourtId] int NOT NULL,
    [AmenityId] int NOT NULL,
    CONSTRAINT [PK_CourtAmenity] PRIMARY KEY ([Id]),
    CONSTRAINT [FK_CourtAmenity_Amenity_AmenityId] FOREIGN KEY ([AmenityId]) REFERENCES [Amenity] ([Id]),
    CONSTRAINT [FK_CourtAmenity_Court_CourtId] FOREIGN KEY ([CourtId]) REFERENCES [Court] ([Id])
);
GO


CREATE TABLE [CourtPhoto] (
    [Id] int NOT NULL IDENTITY,
    [CourtId] int NOT NULL,
    [Path] nvarchar(400) NOT NULL,
    [ThumbnailPath] nvarchar(400) NOT NULL,
    [IsPrimary] bit NOT NULL,
    CONSTRAINT [PK_CourtPhoto] PRIMARY KEY ([Id]),
    CONSTRAINT [FK_CourtPhoto_Court_CourtId] FOREIGN KEY ([CourtId]) REFERENCES [Court] ([Id])
);
GO


CREATE TABLE [OpeningHours] (
    [Id] int NOT NULL IDENTITY,
    [CourtId] int NOT NULL,
    [IsoDay] int NOT NULL,
    [StartMinute] int NOT NULL,
    [EndMinute] int NOT NULL,
    CONSTRAINT [PK_OpeningHours] PRIMARY KEY ([Id]),
    CONSTRAINT [CK_OpeningHours] CHECK (IsoDay BETWEEN 1 AND 7 AND StartMinute>=0 AND EndMinute<=1440 AND StartMinute<EndMinute AND StartMinute%60=0 AND EndMinute%60=0),
    CONSTRAINT [FK_OpeningHours_Court_CourtId] FOREIGN KEY ([CourtId]) REFERENCES [Court] ([Id])
);
GO


CREATE TABLE [Rate] (
    [Id] int NOT NULL IDENTITY,
    [CourtId] int NOT NULL,
    [IsoDay] int NOT NULL,
    [StartMinute] int NOT NULL,
    [EndMinute] int NOT NULL,
    [ValidFrom] date NOT NULL,
    [ValidUntil] date NULL,
    [HourlyPrice] decimal(12,2) NOT NULL,
    CONSTRAINT [PK_Rate] PRIMARY KEY ([Id]),
    CONSTRAINT [AK_Rate_Id_CourtId] UNIQUE ([Id], [CourtId]),
    CONSTRAINT [CK_Rate] CHECK (IsoDay BETWEEN 1 AND 7 AND StartMinute>=0 AND EndMinute<=1440 AND StartMinute<EndMinute AND StartMinute%60=0 AND EndMinute%60=0 AND HourlyPrice>0 AND (ValidUntil IS NULL OR ValidUntil>ValidFrom)),
    CONSTRAINT [FK_Rate_Court_CourtId] FOREIGN KEY ([CourtId]) REFERENCES [Court] ([Id])
);
GO


CREATE TABLE [TimeSlot] (
    [Id] int NOT NULL IDENTITY,
    [CourtId] int NOT NULL,
    [RateId] int NOT NULL,
    [StartUtc] datetime2 NOT NULL,
    [Enabled] bit NOT NULL,
    [Version] rowversion NOT NULL,
    CONSTRAINT [PK_TimeSlot] PRIMARY KEY ([Id]),
    CONSTRAINT [CK_TimeSlot] CHECK (DATEPART(minute,StartUtc)=0 AND DATEPART(second,StartUtc)=0 AND DATEPART(nanosecond,StartUtc)=0),
    CONSTRAINT [FK_TimeSlot_Court_CourtId] FOREIGN KEY ([CourtId]) REFERENCES [Court] ([Id]),
    CONSTRAINT [FK_TimeSlot_Rate_RateId_CourtId] FOREIGN KEY ([RateId], [CourtId]) REFERENCES [Rate] ([Id], [CourtId])
);
GO


CREATE TABLE [Booking] (
    [Id] int NOT NULL IDENTITY,
    [UserId] int NOT NULL,
    [TimeSlotId] int NOT NULL,
    [StatusId] int NOT NULL,
    [MethodId] int NOT NULL,
    [CreatedUtc] datetime2 NOT NULL,
    [HoldUntilUtc] datetime2 NULL,
    [QuotedAmount] decimal(12,2) NOT NULL,
    [Version] rowversion NOT NULL,
    CONSTRAINT [PK_Booking] PRIMARY KEY ([Id]),
    CONSTRAINT [CK_Booking] CHECK (QuotedAmount > 0 AND (HoldUntilUtc IS NULL OR HoldUntilUtc > CreatedUtc) AND (StatusId <> 1 OR MethodId <> 1 OR HoldUntilUtc IS NOT NULL)),
    CONSTRAINT [FK_Booking_BookingStatus_StatusId] FOREIGN KEY ([StatusId]) REFERENCES [BookingStatus] ([Id]),
    CONSTRAINT [FK_Booking_PaymentMethod_MethodId] FOREIGN KEY ([MethodId]) REFERENCES [PaymentMethod] ([Id]),
    CONSTRAINT [FK_Booking_TimeSlot_TimeSlotId] FOREIGN KEY ([TimeSlotId]) REFERENCES [TimeSlot] ([Id]),
    CONSTRAINT [FK_Booking_User_UserId] FOREIGN KEY ([UserId]) REFERENCES [User] ([Id])
);
GO


CREATE TABLE [BookingEvent] (
    [Id] int NOT NULL IDENTITY,
    [BookingId] int NOT NULL,
    [FromStatusId] int NULL,
    [ToStatusId] int NOT NULL,
    [ActorId] int NULL,
    [AtUtc] datetime2 NOT NULL,
    [Description] nvarchar(500) NOT NULL,
    [IsRejection] bit NOT NULL,
    [Reason] nvarchar(500) NULL,
    CONSTRAINT [PK_BookingEvent] PRIMARY KEY ([Id]),
    CONSTRAINT [CK_BookingEvent] CHECK (IsRejection=0 OR (ActorId IS NOT NULL AND FromStatusId IS NOT NULL AND FromStatusId=1 AND ToStatusId=4 AND Reason IS NOT NULL AND LEN(TRIM(Reason))>0)),
    CONSTRAINT [FK_BookingEvent_BookingStatus_FromStatusId] FOREIGN KEY ([FromStatusId]) REFERENCES [BookingStatus] ([Id]),
    CONSTRAINT [FK_BookingEvent_BookingStatus_ToStatusId] FOREIGN KEY ([ToStatusId]) REFERENCES [BookingStatus] ([Id]),
    CONSTRAINT [FK_BookingEvent_Booking_BookingId] FOREIGN KEY ([BookingId]) REFERENCES [Booking] ([Id]),
    CONSTRAINT [FK_BookingEvent_User_ActorId] FOREIGN KEY ([ActorId]) REFERENCES [User] ([Id])
);
GO


CREATE TABLE [Notification] (
    [Id] int NOT NULL IDENTITY,
    [UserId] int NOT NULL,
    [BookingId] int NOT NULL,
    [Title] nvarchar(160) NOT NULL,
    [Body] nvarchar(1500) NOT NULL,
    [CreatedUtc] datetime2 NOT NULL,
    [ReadUtc] datetime2 NULL,
    [MessageKey] uniqueidentifier NOT NULL,
    CONSTRAINT [PK_Notification] PRIMARY KEY ([Id]),
    CONSTRAINT [FK_Notification_Booking_BookingId] FOREIGN KEY ([BookingId]) REFERENCES [Booking] ([Id]),
    CONSTRAINT [FK_Notification_User_UserId] FOREIGN KEY ([UserId]) REFERENCES [User] ([Id])
);
GO


CREATE TABLE [OutboxMessage] (
    [Id] int NOT NULL IDENTITY,
    [BookingId] int NOT NULL,
    [MessageKey] uniqueidentifier NOT NULL,
    [EventType] nvarchar(80) NOT NULL,
    [Payload] nvarchar(4000) NOT NULL,
    [CreatedUtc] datetime2 NOT NULL,
    [AvailableUtc] datetime2 NOT NULL,
    [PublishedUtc] datetime2 NULL,
    [Attempts] int NOT NULL,
    [LastError] nvarchar(500) NULL,
    [Version] rowversion NOT NULL,
    CONSTRAINT [PK_OutboxMessage] PRIMARY KEY ([Id]),
    CONSTRAINT [CK_OutboxMessage] CHECK (Attempts>=0),
    CONSTRAINT [FK_OutboxMessage_Booking_BookingId] FOREIGN KEY ([BookingId]) REFERENCES [Booking] ([Id])
);
GO


CREATE TABLE [Payment] (
    [Id] int NOT NULL IDENTITY,
    [BookingId] int NOT NULL,
    [StatusId] int NOT NULL,
    [RequestKey] uniqueidentifier NOT NULL DEFAULT (NEWID()),
    [OrderId] nvarchar(128) NULL,
    [TransactionId] nvarchar(128) NULL,
    [Amount] decimal(12,2) NOT NULL,
    [CreatedUtc] datetime2 NOT NULL,
    [PaidUtc] datetime2 NULL,
    [RecordedById] int NULL,
    [NextCheckUtc] datetime2 NULL,
    [Version] rowversion NOT NULL,
    CONSTRAINT [PK_Payment] PRIMARY KEY ([Id]),
    CONSTRAINT [CK_Payment] CHECK (Amount>0 AND ((StatusId=2 AND PaidUtc IS NOT NULL AND PaidUtc>=CreatedUtc) OR (StatusId<>2 AND PaidUtc IS NULL))),
    CONSTRAINT [FK_Payment_Booking_BookingId] FOREIGN KEY ([BookingId]) REFERENCES [Booking] ([Id]),
    CONSTRAINT [FK_Payment_PaymentStatus_StatusId] FOREIGN KEY ([StatusId]) REFERENCES [PaymentStatus] ([Id]),
    CONSTRAINT [FK_Payment_User_RecordedById] FOREIGN KEY ([RecordedById]) REFERENCES [User] ([Id])
);
GO


CREATE TABLE [Review] (
    [Id] int NOT NULL IDENTITY,
    [BookingId] int NOT NULL,
    [Rating] int NOT NULL,
    [Body] nvarchar(1500) NULL,
    [CreatedUtc] datetime2 NOT NULL,
    CONSTRAINT [PK_Review] PRIMARY KEY ([Id]),
    CONSTRAINT [CK_Review] CHECK (Rating BETWEEN 1 AND 5),
    CONSTRAINT [FK_Review_Booking_BookingId] FOREIGN KEY ([BookingId]) REFERENCES [Booking] ([Id])
);
GO


CREATE TABLE [Refund] (
    [Id] int NOT NULL IDENTITY,
    [PaymentId] int NOT NULL,
    [StatusId] int NOT NULL,
    [RequestedById] int NULL,
    [IsAutomatic] bit NOT NULL,
    [RequestKey] uniqueidentifier NOT NULL,
    [ProviderRefundId] nvarchar(128) NULL,
    [Amount] decimal(12,2) NOT NULL,
    [Reason] nvarchar(500) NOT NULL,
    [RequestedUtc] datetime2 NOT NULL,
    [RefundedUtc] datetime2 NULL,
    [NextCheckUtc] datetime2 NULL,
    [Version] rowversion NOT NULL,
    CONSTRAINT [PK_Refund] PRIMARY KEY ([Id]),
    CONSTRAINT [CK_Refund] CHECK (Amount>0 AND ((StatusId=2 AND RefundedUtc IS NOT NULL AND RefundedUtc>=RequestedUtc) OR (StatusId<>2 AND RefundedUtc IS NULL))),
    CONSTRAINT [FK_Refund_Payment_PaymentId] FOREIGN KEY ([PaymentId]) REFERENCES [Payment] ([Id]),
    CONSTRAINT [FK_Refund_RefundStatus_StatusId] FOREIGN KEY ([StatusId]) REFERENCES [RefundStatus] ([Id]),
    CONSTRAINT [FK_Refund_User_RequestedById] FOREIGN KEY ([RequestedById]) REFERENCES [User] ([Id])
);
GO


IF EXISTS (SELECT * FROM [sys].[identity_columns] WHERE [name] IN (N'Id', N'Code', N'Name') AND [object_id] = OBJECT_ID(N'[BookingStatus]'))
    SET IDENTITY_INSERT [BookingStatus] ON;
INSERT INTO [BookingStatus] ([Id], [Code], [Name])
VALUES (1, N'Pending', N'Na čekanju'),
(2, N'Confirmed', N'Potvrđena'),
(3, N'Completed', N'Završena'),
(4, N'Cancelled', N'Otkazana');
IF EXISTS (SELECT * FROM [sys].[identity_columns] WHERE [name] IN (N'Id', N'Code', N'Name') AND [object_id] = OBJECT_ID(N'[BookingStatus]'))
    SET IDENTITY_INSERT [BookingStatus] OFF;
GO


IF EXISTS (SELECT * FROM [sys].[identity_columns] WHERE [name] IN (N'Id', N'Code', N'Name') AND [object_id] = OBJECT_ID(N'[PaymentMethod]'))
    SET IDENTITY_INSERT [PaymentMethod] ON;
INSERT INTO [PaymentMethod] ([Id], [Code], [Name])
VALUES (1, N'PayPal', N'PayPal'),
(2, N'Cash', N'Gotovina');
IF EXISTS (SELECT * FROM [sys].[identity_columns] WHERE [name] IN (N'Id', N'Code', N'Name') AND [object_id] = OBJECT_ID(N'[PaymentMethod]'))
    SET IDENTITY_INSERT [PaymentMethod] OFF;
GO


IF EXISTS (SELECT * FROM [sys].[identity_columns] WHERE [name] IN (N'Id', N'Code', N'Name') AND [object_id] = OBJECT_ID(N'[PaymentStatus]'))
    SET IDENTITY_INSERT [PaymentStatus] ON;
INSERT INTO [PaymentStatus] ([Id], [Code], [Name])
VALUES (1, N'Pending', N'U obradi'),
(2, N'Paid', N'Naplaćeno'),
(3, N'Failed', N'Neuspjelo'),
(4, N'Voided', N'Stornirano');
IF EXISTS (SELECT * FROM [sys].[identity_columns] WHERE [name] IN (N'Id', N'Code', N'Name') AND [object_id] = OBJECT_ID(N'[PaymentStatus]'))
    SET IDENTITY_INSERT [PaymentStatus] OFF;
GO


IF EXISTS (SELECT * FROM [sys].[identity_columns] WHERE [name] IN (N'Id', N'Code', N'Name') AND [object_id] = OBJECT_ID(N'[RefundStatus]'))
    SET IDENTITY_INSERT [RefundStatus] ON;
INSERT INTO [RefundStatus] ([Id], [Code], [Name])
VALUES (1, N'Pending', N'U obradi'),
(2, N'Refunded', N'Vraćeno'),
(3, N'Failed', N'Neuspjelo');
IF EXISTS (SELECT * FROM [sys].[identity_columns] WHERE [name] IN (N'Id', N'Code', N'Name') AND [object_id] = OBJECT_ID(N'[RefundStatus]'))
    SET IDENTITY_INSERT [RefundStatus] OFF;
GO


CREATE UNIQUE INDEX [IX_Amenity_Name] ON [Amenity] ([Name]);
GO


CREATE INDEX [IX_Booking_MethodId] ON [Booking] ([MethodId]);
GO


CREATE INDEX [IX_Booking_StatusId_HoldUntilUtc] ON [Booking] ([StatusId], [HoldUntilUtc]);
GO


CREATE UNIQUE INDEX [IX_Booking_TimeSlotId] ON [Booking] ([TimeSlotId]) WHERE [StatusId] IN (1,2,3);
GO


CREATE INDEX [IX_Booking_UserId_CreatedUtc] ON [Booking] ([UserId], [CreatedUtc]);
GO


CREATE INDEX [IX_BookingEvent_ActorId] ON [BookingEvent] ([ActorId]);
GO


CREATE INDEX [IX_BookingEvent_BookingId_AtUtc] ON [BookingEvent] ([BookingId], [AtUtc]);
GO


CREATE INDEX [IX_BookingEvent_FromStatusId] ON [BookingEvent] ([FromStatusId]);
GO


CREATE INDEX [IX_BookingEvent_ToStatusId] ON [BookingEvent] ([ToStatusId]);
GO


CREATE UNIQUE INDEX [IX_BookingStatus_Code] ON [BookingStatus] ([Code]);
GO


CREATE UNIQUE INDEX [IX_BookingStatus_Name] ON [BookingStatus] ([Name]);
GO


CREATE INDEX [IX_Center_CityId] ON [Center] ([CityId]);
GO


CREATE UNIQUE INDEX [IX_City_Name] ON [City] ([Name]);
GO


CREATE UNIQUE INDEX [IX_Court_CenterId_Name] ON [Court] ([CenterId], [Name]);
GO


CREATE INDEX [IX_Court_SportId_Name] ON [Court] ([SportId], [Name]);
GO


CREATE INDEX [IX_CourtAmenity_AmenityId] ON [CourtAmenity] ([AmenityId]);
GO


CREATE UNIQUE INDEX [IX_CourtAmenity_CourtId_AmenityId] ON [CourtAmenity] ([CourtId], [AmenityId]);
GO


CREATE UNIQUE INDEX [IX_CourtPhoto_CourtId] ON [CourtPhoto] ([CourtId]) WHERE [IsPrimary] = 1;
GO


CREATE INDEX [IX_FavoriteSport_SportId] ON [FavoriteSport] ([SportId]);
GO


CREATE UNIQUE INDEX [IX_FavoriteSport_UserId_SportId] ON [FavoriteSport] ([UserId], [SportId]);
GO


CREATE INDEX [IX_Notification_BookingId] ON [Notification] ([BookingId]);
GO


CREATE UNIQUE INDEX [IX_Notification_MessageKey] ON [Notification] ([MessageKey]);
GO


CREATE INDEX [IX_Notification_UserId_ReadUtc_CreatedUtc] ON [Notification] ([UserId], [ReadUtc], [CreatedUtc]);
GO


CREATE UNIQUE INDEX [IX_OpeningHours_CourtId_IsoDay_StartMinute] ON [OpeningHours] ([CourtId], [IsoDay], [StartMinute]);
GO


CREATE INDEX [IX_OutboxMessage_BookingId] ON [OutboxMessage] ([BookingId]);
GO


CREATE UNIQUE INDEX [IX_OutboxMessage_MessageKey] ON [OutboxMessage] ([MessageKey]);
GO


CREATE INDEX [IX_OutboxMessage_PublishedUtc_AvailableUtc] ON [OutboxMessage] ([PublishedUtc], [AvailableUtc]);
GO


CREATE UNIQUE INDEX [IX_Payment_BookingId] ON [Payment] ([BookingId]) WHERE [StatusId] IN (1,2);
GO


CREATE INDEX [IX_Payment_NextCheckUtc] ON [Payment] ([NextCheckUtc]);
GO


CREATE UNIQUE INDEX [IX_Payment_OrderId] ON [Payment] ([OrderId]) WHERE [OrderId] IS NOT NULL;
GO


CREATE INDEX [IX_Payment_PaidUtc] ON [Payment] ([PaidUtc]);
GO


CREATE INDEX [IX_Payment_RecordedById] ON [Payment] ([RecordedById]);
GO


CREATE UNIQUE INDEX [IX_Payment_RequestKey] ON [Payment] ([RequestKey]);
GO


CREATE INDEX [IX_Payment_StatusId] ON [Payment] ([StatusId]);
GO


CREATE UNIQUE INDEX [IX_Payment_TransactionId] ON [Payment] ([TransactionId]) WHERE [TransactionId] IS NOT NULL;
GO


CREATE UNIQUE INDEX [IX_PaymentMethod_Code] ON [PaymentMethod] ([Code]);
GO


CREATE UNIQUE INDEX [IX_PaymentMethod_Name] ON [PaymentMethod] ([Name]);
GO


CREATE UNIQUE INDEX [IX_PaymentStatus_Code] ON [PaymentStatus] ([Code]);
GO


CREATE UNIQUE INDEX [IX_PaymentStatus_Name] ON [PaymentStatus] ([Name]);
GO


CREATE UNIQUE INDEX [IX_Rate_CourtId_IsoDay_ValidFrom_StartMinute] ON [Rate] ([CourtId], [IsoDay], [ValidFrom], [StartMinute]);
GO


CREATE INDEX [IX_Refund_NextCheckUtc] ON [Refund] ([NextCheckUtc]);
GO


CREATE UNIQUE INDEX [IX_Refund_PaymentId] ON [Refund] ([PaymentId]);
GO


CREATE UNIQUE INDEX [IX_Refund_ProviderRefundId] ON [Refund] ([ProviderRefundId]) WHERE [ProviderRefundId] IS NOT NULL;
GO


CREATE INDEX [IX_Refund_RefundedUtc] ON [Refund] ([RefundedUtc]);
GO


CREATE INDEX [IX_Refund_RequestedById] ON [Refund] ([RequestedById]);
GO


CREATE UNIQUE INDEX [IX_Refund_RequestKey] ON [Refund] ([RequestKey]);
GO


CREATE INDEX [IX_Refund_StatusId] ON [Refund] ([StatusId]);
GO


CREATE UNIQUE INDEX [IX_RefundStatus_Code] ON [RefundStatus] ([Code]);
GO


CREATE UNIQUE INDEX [IX_RefundStatus_Name] ON [RefundStatus] ([Name]);
GO


CREATE UNIQUE INDEX [IX_ResetToken_TokenHash] ON [ResetToken] ([TokenHash]);
GO


CREATE INDEX [IX_ResetToken_UserId] ON [ResetToken] ([UserId]);
GO


CREATE UNIQUE INDEX [IX_Review_BookingId] ON [Review] ([BookingId]);
GO


CREATE UNIQUE INDEX [IX_Role_Name] ON [Role] ([Name]);
GO


CREATE INDEX [IX_SearchEntry_CityId] ON [SearchEntry] ([CityId]);
GO


CREATE INDEX [IX_SearchEntry_SportId] ON [SearchEntry] ([SportId]);
GO


CREATE INDEX [IX_SearchEntry_UserId_CreatedUtc] ON [SearchEntry] ([UserId], [CreatedUtc]);
GO


CREATE UNIQUE INDEX [IX_Sport_Name] ON [Sport] ([Name]);
GO


CREATE UNIQUE INDEX [IX_TimeSlot_CourtId_StartUtc] ON [TimeSlot] ([CourtId], [StartUtc]);
GO


CREATE INDEX [IX_TimeSlot_RateId_CourtId] ON [TimeSlot] ([RateId], [CourtId]);
GO


CREATE UNIQUE INDEX [IX_User_Email] ON [User] ([Email]);
GO


CREATE INDEX [IX_User_RoleId] ON [User] ([RoleId]);
GO


CREATE UNIQUE INDEX [IX_User_Username] ON [User] ([Username]);
GO
