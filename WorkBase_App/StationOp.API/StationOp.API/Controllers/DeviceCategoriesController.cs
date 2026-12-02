using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using StationOp.API.Data;
using StationOp.API.Models;
using System.Linq;

public class DeviceCategoryRequest
{
    public string CategoryName { get; set; } = null!;
}

[ApiController]
[Route("api/[controller]")]
[Authorize]
public class DeviceCategoriesController : ControllerBase
{
    private readonly StationOpDbContext _context;
    public DeviceCategoriesController(StationOpDbContext context) => _context = context;

    [HttpGet]
    public IActionResult GetAll()
    {
        var list = _context.DeviceCategories
            .Select(c => new
            {
                c.CategoryId,
                c.CategoryName,
                DeviceCount = c.Devices.Count
            })
            .ToList();
        return Ok(list);
    }

    [HttpGet("{id}")]
    public IActionResult GetById(int id)
    {
        var c = _context.DeviceCategories.FirstOrDefault(x => x.CategoryId == id);
        if (c == null) return NotFound(new { message = "Không tìm thấy loại thiết bị" });
        return Ok(new { c.CategoryId, c.CategoryName });
    }

    [HttpPost]
    [Authorize(Roles = "Admin")]
    public IActionResult Create(DeviceCategoryRequest request)
    {
        if (string.IsNullOrWhiteSpace(request.CategoryName))
            return BadRequest(new { message = "Tên loại thiết bị là bắt buộc" });

        var exists = _context.DeviceCategories.Any(c => c.CategoryName == request.CategoryName);
        if (exists) return BadRequest(new { message = "Loại thiết bị này đã tồn tại" });

        var category = new DeviceCategory { CategoryName = request.CategoryName };
        _context.DeviceCategories.Add(category);
        _context.SaveChanges();
        return Ok(new { category.CategoryId, category.CategoryName });
    }

    [HttpPut("{id}")]
    [Authorize(Roles = "Admin")]
    public IActionResult Update(int id, DeviceCategoryRequest request)
    {
        var category = _context.DeviceCategories.FirstOrDefault(c => c.CategoryId == id);
        if (category == null) return NotFound(new { message = "Không tìm thấy loại thiết bị" });

        if (string.IsNullOrWhiteSpace(request.CategoryName))
            return BadRequest(new { message = "Tên loại thiết bị là bắt buộc" });

        category.CategoryName = request.CategoryName;
        _context.SaveChanges();
        return Ok(new { category.CategoryId, category.CategoryName });
    }

    [HttpDelete("{id}")]
    [Authorize(Roles = "Admin")]
    public IActionResult Delete(int id)
    {
        var category = _context.DeviceCategories.FirstOrDefault(c => c.CategoryId == id);
        if (category == null) return NotFound(new { message = "Không tìm thấy loại thiết bị" });

        var affectedDevices = _context.Devices.Where(d => d.CategoryId == id).ToList();
        foreach (var d in affectedDevices) d.CategoryId = null;

        _context.DeviceCategories.Remove(category);
        _context.SaveChanges();
        return Ok(new { message = "Đã xóa loại thiết bị", unlinkedDevices = affectedDevices.Count });
    }
}