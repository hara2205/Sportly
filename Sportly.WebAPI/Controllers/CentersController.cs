using Sportly.Model;
using Sportly.Services.Catalog;

namespace Sportly.WebAPI.Controllers;

public sealed class CentersController(CenterService service)
    : BaseCRUDController<CenterDto,CenterSearch,CenterRequest,CenterRequest>(service);
