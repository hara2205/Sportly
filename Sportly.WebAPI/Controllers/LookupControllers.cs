using Microsoft.AspNetCore.Authorization;
using Sportly.Model;
using Sportly.Services.Catalog;
using Sportly.Services.Database;

namespace Sportly.WebAPI.Controllers;

public sealed class CitiesController(LookupService<City> service)
    : BaseCRUDController<LookupDto,BaseSearchObject,LookupRequest,LookupRequest>(service);

public sealed class SportsController(LookupService<Sport> service)
    : BaseCRUDController<LookupDto,BaseSearchObject,LookupRequest,LookupRequest>(service);

public sealed class AmenitiesController(LookupService<Amenity> service)
    : BaseCRUDController<LookupDto,BaseSearchObject,LookupRequest,LookupRequest>(service);

[Authorize(Roles = Roles.Admin)]
public sealed class RolesController(LookupService<Role> service)
    : BaseCRUDController<LookupDto,BaseSearchObject,LookupRequest,LookupRequest>(service);

public sealed class BookingStatusesController(LookupService<BookingStatus> service)
    : BaseCRUDController<LookupDto,BaseSearchObject,LookupRequest,LookupRequest>(service);

public sealed class PaymentStatusesController(LookupService<PaymentStatus> service)
    : BaseCRUDController<LookupDto,BaseSearchObject,LookupRequest,LookupRequest>(service);

public sealed class RefundStatusesController(LookupService<RefundStatus> service)
    : BaseCRUDController<LookupDto,BaseSearchObject,LookupRequest,LookupRequest>(service);

public sealed class PaymentMethodsController(LookupService<PaymentMethod> service)
    : BaseCRUDController<LookupDto,BaseSearchObject,LookupRequest,LookupRequest>(service);
