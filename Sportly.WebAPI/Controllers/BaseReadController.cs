using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Sportly.Model;
using Sportly.Services;

namespace Sportly.WebAPI.Controllers;

[ApiController, Authorize, Route("api/[controller]")]
public abstract class BaseReadController<TDto,TSearch>(IBaseReadService<TDto,TSearch> service) : ControllerBase
    where TSearch : BaseSearchObject
{
    [HttpGet]
    public Task<PageResult<TDto>> GetAll([FromQuery] TSearch search, CancellationToken ct) =>
        service.GetAllAsync(search, ct);

    [HttpGet("{id:int:min(1)}")]
    public Task<TDto> GetById(int id, CancellationToken ct) => service.GetByIdAsync(id, ct);
}
