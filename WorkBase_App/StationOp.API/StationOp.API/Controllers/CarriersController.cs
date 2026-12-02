using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using StationOp.API.Data;
using StationOp.API.Models;

namespace StationOp.API.Controllers;

public class CarrierRequest
{
    public string CarrierName { get; set; } = null!;
    public string? Note { get; set; }
}

[ApiController]
[Route("api/[controller]")]
[Authorize]
public class CarriersController : ControllerBase
{
    private readonly StationOpDbContext _context;

    public CarriersController(StationOpDbContext context)
    {
        _context = context;
    }

    [HttpGet]
    public async Task<ActionResult<IEnumerable<Carrier>>> GetCarriers()
    {
        return await _context.Carriers
            .AsNoTracking()
            .OrderBy(c => c.CarrierName)
            .ToListAsync();
    }

    [HttpGet("{id}")]
    public async Task<ActionResult<Carrier>> GetCarrier(int id)
    {
        var carrier = await _context.Carriers.AsNoTracking().FirstOrDefaultAsync(c => c.CarrierId == id);
        if (carrier == null) return NotFound(new { message = "Không tìm thấy nhà mạng" });
        return carrier;
    }

    [HttpPost]
    public async Task<IActionResult> Create(CarrierRequest request)
    {
        if (string.IsNullOrWhiteSpace(request.CarrierName))
            return BadRequest(new { message = "Tên nhà mạng là bắt buộc" });

        var exists = await _context.Carriers.AnyAsync(c => c.CarrierName == request.CarrierName.Trim());
        if (exists) return BadRequest(new { message = "Nhà mạng này đã tồn tại" });

        var carrier = new Carrier { CarrierName = request.CarrierName.Trim(), Note = request.Note?.Trim() };
        _context.Carriers.Add(carrier);
        await _context.SaveChangesAsync();
        return Ok(carrier);
    }

    [HttpPut("{id}")]
    public async Task<IActionResult> Update(int id, CarrierRequest request)
    {
        var carrier = await _context.Carriers.FirstOrDefaultAsync(c => c.CarrierId == id);
        if (carrier == null) return NotFound(new { message = "Không tìm thấy nhà mạng" });

        if (string.IsNullOrWhiteSpace(request.CarrierName))
            return BadRequest(new { message = "Tên nhà mạng là bắt buộc" });

        var duplicated = await _context.Carriers.AnyAsync(c => c.CarrierId != id && c.CarrierName == request.CarrierName.Trim());
        if (duplicated) return BadRequest(new { message = "Tên nhà mạng này đã được dùng cho một nhà mạng khác" });

        carrier.CarrierName = request.CarrierName.Trim();
        carrier.Note = request.Note?.Trim();
        await _context.SaveChangesAsync();
        return Ok(carrier);
    }

    [HttpDelete("{id}")]
    public async Task<IActionResult> Delete(int id)
    {
        var carrier = await _context.Carriers.FirstOrDefaultAsync(c => c.CarrierId == id);
        if (carrier == null) return NotFound(new { message = "Không tìm thấy nhà mạng" });

        var hasDevices = await _context.DevicePartners.AnyAsync(link => link.CarrierId == id);
        if (hasDevices)
            return BadRequest(new { message = "Không thể xóa: đối tác này vẫn đang được liên kết với thiết bị" });

        _context.Carriers.Remove(carrier);
        await _context.SaveChangesAsync();
        return NoContent();
    }
}
