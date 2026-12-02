using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using StationOp.API.Models;
using StationOp.API.Services;

namespace StationOp.API.Controllers;

[ApiController]
[Route("api/[controller]")]
public sealed class WorkspaceConfigurationController : ControllerBase
{
    private readonly WorkspaceConfigurationStore _store;

    public WorkspaceConfigurationController(WorkspaceConfigurationStore store)
    {
        _store = store;
    }

    [AllowAnonymous]
    [HttpGet]
    public async Task<ActionResult<WorkspaceConfiguration>> Get(CancellationToken cancellationToken)
    {
        return Ok(await _store.GetAsync(cancellationToken));
    }

    [AllowAnonymous]
    [HttpGet("templates")]
    public ActionResult<IReadOnlyList<WorkspaceTemplate>> GetTemplates()
    {
        return Ok(_store.GetTemplates());
    }

    [Authorize]
    [HttpPost]
    public async Task<ActionResult<WorkspaceConfiguration>> Configure(
        [FromBody] ConfigureWorkspaceRequest request,
        CancellationToken cancellationToken)
    {
        var current = await _store.GetAsync(cancellationToken);
        if (current.IsConfigured && !User.IsInRole("Admin"))
        {
            return Forbid();
        }
        try
        {
            return Ok(await _store.ConfigureAsync(request, cancellationToken));
        }
        catch (ArgumentException error)
        {
            return BadRequest(new { message = error.Message });
        }
    }
}
