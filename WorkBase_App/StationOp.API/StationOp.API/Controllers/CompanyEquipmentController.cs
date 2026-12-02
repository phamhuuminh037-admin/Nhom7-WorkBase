using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using StationOp.API.Data;
using StationOp.API.Models;

namespace StationOp.API.Controllers;

public class CompanyEquipmentRequest
{
    public string EquipmentName { get; set; } = null!;
    public int? CategoryId { get; set; }
    public string? EquipmentCode { get; set; }
    public bool IsConsumable { get; set; }
    public string? Unit { get; set; }
    public string? Note { get; set; }
}

[ApiController]
[Route("api/[controller]")]
[Authorize]
public class CompanyEquipmentController : ControllerBase
{
    private readonly StationOpDbContext _context;
    public CompanyEquipmentController(StationOpDbContext context) => _context = context;

    [HttpGet]
    public async Task<IActionResult> GetAll([FromQuery] string? q)
    {
        var query = _context.CompanyEquipment.AsNoTracking();
        if (!string.IsNullOrWhiteSpace(q))
            query = query.Where(e => e.EquipmentName.Contains(q) || (e.Note != null && e.Note.Contains(q)));
        var result = await query
            .OrderBy(e => e.EquipmentName)
            .Select(e => new
            {
                e.EquipmentId,
                e.EquipmentName,
                e.CategoryId,
                CategoryName = e.Category != null ? e.Category.CategoryName : null,
                e.EquipmentCode,
                e.IsConsumable,
                e.Unit,
                e.Note,
                e.CreatedAt
            })
            .ToListAsync();
        return Ok(result);
    }

    [HttpPost]
    public async Task<IActionResult> Create(CompanyEquipmentRequest request)
    {
        if (string.IsNullOrWhiteSpace(request.EquipmentName))
            return BadRequest(new { message = "Tên thiết bị là bắt buộc" });
        var equipment = new CompanyEquipment
        {
            EquipmentName = request.EquipmentName.Trim(),
            CategoryId = request.CategoryId,
            EquipmentCode = request.EquipmentCode?.Trim(),
            IsConsumable = request.IsConsumable,
            Unit = request.Unit?.Trim(),
            Note = request.Note?.Trim(),
            CreatedAt = DateTime.Now
        };
        _context.CompanyEquipment.Add(equipment);
        await _context.SaveChangesAsync();
        return Ok(new
        {
            equipment.EquipmentId,
            equipment.EquipmentName,
            equipment.CategoryId,
            equipment.EquipmentCode,
            equipment.IsConsumable,
            equipment.Unit,
            equipment.Note,
            equipment.CreatedAt
        });
    }

    [HttpPut("{id}")]
    public async Task<IActionResult> Update(int id, CompanyEquipmentRequest request)
    {
        var equipment = await _context.CompanyEquipment.FindAsync(id);
        if (equipment == null) return NotFound(new { message = "Không tìm thấy thiết bị công ty" });
        if (string.IsNullOrWhiteSpace(request.EquipmentName))
            return BadRequest(new { message = "Tên thiết bị là bắt buộc" });
        equipment.EquipmentName = request.EquipmentName.Trim();
        equipment.CategoryId = request.CategoryId;
        equipment.EquipmentCode = request.EquipmentCode?.Trim();
        equipment.IsConsumable = request.IsConsumable;
        equipment.Unit = request.Unit?.Trim();
        equipment.Note = request.Note?.Trim();
        await _context.SaveChangesAsync();
        return Ok(equipment);
    }
}
