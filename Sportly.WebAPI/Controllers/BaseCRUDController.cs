using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Sportly.Model;
using Sportly.Services;

namespace Sportly.WebAPI.Controllers;

public abstract class BaseCRUDController<TDto,TSearch,TInsert,TUpdate>(
    IBaseCRUDService<TDto,TSearch,TInsert,TUpdate> service) : BaseReadController<TDto,TSearch>(service)
    where TSearch : BaseSearchObject
{
    [HttpPost, Authorize(Roles = Roles.Admin)]
    public async Task<ActionResult<TDto>> Insert([FromBody] TInsert request, CancellationToken ct)
    {
        var result = await service.InsertAsync(request, ct);
        return StatusCode(StatusCodes.Status201Created, result);
    }

    [HttpPut("{id:int:min(1)}"), Authorize(Roles = Roles.Admin)]
    public Task<TDto> Update(int id, [FromBody] TUpdate request, CancellationToken ct) =>
        service.UpdateAsync(id, request, ct);

    [HttpDelete("{id:int:min(1)}"), Authorize(Roles = Roles.Admin)]
    public async Task<IActionResult> Delete(int id, CancellationToken ct)
    {
        await service.DeleteAsync(id, ct);
        return NoContent();
    }
}
