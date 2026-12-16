using Mapster;
using Sportly.Model;
using Sportly.Services.Database;

namespace Sportly.Services;

public static class Mapping
{
    public static TypeAdapterConfig Create()
    {
        var maps = new TypeAdapterConfig();
        maps.NewConfig<User, ProfileDto>();
        maps.NewConfig<User, UserDto>();
        maps.NewConfig<City, LookupDto>().Ignore(x => x.Code!);
        maps.NewConfig<Sport, LookupDto>().Ignore(x => x.Code!);
        maps.NewConfig<Amenity, LookupDto>().Ignore(x => x.Code!);
        maps.NewConfig<Role, LookupDto>().Ignore(x => x.Code!);
        maps.NewConfig<BookingStatus, LookupDto>();
        maps.NewConfig<PaymentStatus, LookupDto>();
        maps.NewConfig<RefundStatus, LookupDto>();
        maps.NewConfig<PaymentMethod, LookupDto>();
        return maps;
    }
}
