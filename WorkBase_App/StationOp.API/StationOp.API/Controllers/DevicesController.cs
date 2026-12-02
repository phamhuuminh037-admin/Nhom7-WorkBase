using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using StationOp.API.Data;
using StationOp.API.Models;

namespace StationOp.API.Controllers;

public class DeviceRequest
{
    public string DeviceName { get; set; } = null!;
    public string? Status { get; set; }
    public int StationId { get; set; }
    public int? CategoryId { get; set; }
    public string? SerialNumber { get; set; }
    public int? MaxIndex { get; set; }
    public int? CarrierId { get; set; }
    public string? CarrierStationCode { get; set; }
    public int? SourceEquipmentId { get; set; }
}

[ApiController]
[Route("api/[controller]")]
[Authorize]
public class DevicesController : ControllerBase
{
    private readonly StationOpDbContext _context;

    public DevicesController(StationOpDbContext context)
    {
        _context = context;
    }

    [HttpGet]
    public async Task<ActionResult<IEnumerable<object>>> GetDevices()
    {
        var list = await _context.Devices
            .Include(d => d.Category)
            .Include(d => d.Station)
            .AsNoTracking()
            .Select(d => new
            {
                d.DeviceId,
                d.DeviceName,
                d.Status,
                d.StationId,
                StationName = d.Station != null ? d.Station.StationName : null,
                d.CategoryId,
                CategoryName = d.Category != null ? d.Category.CategoryName : null,
                d.SerialNumber,
                d.MaxIndex,
                d.SourceEquipmentId,
                CarrierId = _context.DevicePartners
                    .Where(c => c.DeviceId == d.DeviceId)
                    .Select(c => (int?)c.CarrierId)
                    .FirstOrDefault(),
                CarrierName = _context.DevicePartners
                    .Where(c => c.DeviceId == d.DeviceId)
                    .Select(c => c.Carrier.CarrierName)
                    .FirstOrDefault()
            })
            .ToListAsync();
        return Ok(list);
    }

    [HttpGet("{id}")]
    public async Task<ActionResult<Device>> GetDevice(int id)
    {
        var device = await _context.Devices
            .Include(d => d.Category)
            .AsNoTracking()
            .FirstOrDefaultAsync(d => d.DeviceId == id);

        if (device == null) return NotFound(new { message = "Không tìm thấy thiết bị" });
        return device;
    }

    [HttpPost]
    public async Task<IActionResult> Create(DeviceRequest request)
    {
        if (string.IsNullOrWhiteSpace(request.DeviceName))
            return BadRequest(new { message = "Tên thiết bị là bắt buộc" });

        var stationExists = await _context.Stations.AnyAsync(s => s.StationId == request.StationId);
        if (!stationExists) return NotFound(new { message = "Không tìm thấy trạm" });

        var category = request.CategoryId.HasValue
            ? await _context.DeviceCategories.FirstOrDefaultAsync(c => c.CategoryId == request.CategoryId.Value)
            : null;
        if (request.CategoryId.HasValue && category == null)
            return NotFound(new { message = "Không tìm thấy loại thiết bị" });

        var isMeter = category?.CategoryName == "Đồng hồ điện";
        if (isMeter && !request.CarrierId.HasValue)
            return BadRequest(new { message = "Đồng hồ điện phải chọn nhà mạng/đối tác" });
        if (isMeter && string.IsNullOrWhiteSpace(request.CarrierStationCode))
            return BadRequest(new { message = "Đồng hồ điện phải có mã trạm theo nhà mạng/đối tác" });
        if (request.CarrierId.HasValue &&
            !await _context.Carriers.AnyAsync(c => c.CarrierId == request.CarrierId.Value))
            return NotFound(new { message = "Không tìm thấy nhà mạng/đối tác" });

        var device = new Device
        {
            DeviceName = request.DeviceName.Trim(),
            Status = string.IsNullOrWhiteSpace(request.Status) ? "Hoạt động tốt" : request.Status,
            StationId = request.StationId,
            CategoryId = request.CategoryId,
            SourceEquipmentId = request.SourceEquipmentId,
            SerialNumber = request.SerialNumber,
            MaxIndex = request.MaxIndex
        };
        await using var transaction = await _context.Database.BeginTransactionAsync();
        _context.Devices.Add(device);
        await _context.SaveChangesAsync();

        if (request.CarrierId.HasValue)
        {
            _context.DevicePartners.Add(new DevicePartner
            {
                StationId = request.StationId,
                CarrierId = request.CarrierId.Value,
                DeviceId = device.DeviceId,
                CarrierStationCode = request.CarrierStationCode?.Trim()
                    ?? request.SerialNumber?.Trim()
                    ?? device.DeviceName,
                CreatedAt = DateTime.Now
            });
            await _context.SaveChangesAsync();
        }

        await transaction.CommitAsync();
        return Ok(new
        {
            device.DeviceId,
            device.DeviceName,
            device.StationId,
            device.CategoryId,
            request.CarrierId,
            request.CarrierStationCode
        });
    }

    [HttpPut("{id}")]
    public async Task<IActionResult> Update(int id, DeviceRequest request)
    {
        var device = await _context.Devices.FirstOrDefaultAsync(d => d.DeviceId == id);
        if (device == null) return NotFound(new { message = "Không tìm thấy thiết bị" });

        if (string.IsNullOrWhiteSpace(request.DeviceName))
            return BadRequest(new { message = "Tên thiết bị là bắt buộc" });

        var stationExists = await _context.Stations.AnyAsync(s => s.StationId == request.StationId);
        if (!stationExists) return NotFound(new { message = "Không tìm thấy trạm" });
        var category = request.CategoryId.HasValue
            ? await _context.DeviceCategories.FirstOrDefaultAsync(c => c.CategoryId == request.CategoryId.Value)
            : null;
        if (request.CategoryId.HasValue && category == null)
            return NotFound(new { message = "Không tìm thấy loại thiết bị" });
        var isMeter = category?.CategoryName == "Đồng hồ điện";
        if (isMeter && !request.CarrierId.HasValue)
            return BadRequest(new { message = "Đồng hồ điện phải chọn nhà mạng/đối tác" });
        if (isMeter && string.IsNullOrWhiteSpace(request.CarrierStationCode))
            return BadRequest(new { message = "Đồng hồ điện phải có mã trạm theo nhà mạng/đối tác" });

        await using var transaction = await _context.Database.BeginTransactionAsync();
        device.DeviceName = request.DeviceName.Trim();
        if (!string.IsNullOrWhiteSpace(request.Status)) device.Status = request.Status;
        device.StationId = request.StationId;
        device.CategoryId = request.CategoryId;
        device.SourceEquipmentId = request.SourceEquipmentId;
        device.SerialNumber = request.SerialNumber;
        device.MaxIndex = request.MaxIndex;

        await _context.SaveChangesAsync();
        var links = await _context.DevicePartners.Where(c => c.DeviceId == id).ToListAsync();
        if (request.CarrierId.HasValue)
        {
            var link = links.FirstOrDefault();
            if (link == null)
            {
                link = new DevicePartner
                {
                    DeviceId = id,
                    CreatedAt = DateTime.Now
                };
                _context.DevicePartners.Add(link);
            }
            link.StationId = request.StationId;
            link.CarrierId = request.CarrierId.Value;
            link.CarrierStationCode = request.CarrierStationCode?.Trim()
                ?? request.SerialNumber?.Trim()
                ?? device.DeviceName;
            if (links.Count > 1)
                _context.DevicePartners.RemoveRange(links.Skip(1));
        }
        else if (links.Count > 0)
        {
            _context.DevicePartners.RemoveRange(links);
        }
        await _context.SaveChangesAsync();
        await transaction.CommitAsync();
        return Ok(device);
    }

    [HttpDelete("{id}")]
    [Authorize(Roles = "Admin")]
    public async Task<IActionResult> Delete(int id)
    {
        var device = await _context.Devices.FirstOrDefaultAsync(d => d.DeviceId == id);
        if (device == null) return NotFound(new { message = "Không tìm thấy thiết bị" });

        await CascadeDeleteDeviceData(_context, id);

        _context.Devices.Remove(device);
        await _context.SaveChangesAsync();
        return Ok(new { message = "Đã xóa thiết bị, liên kết đối tác và toàn bộ dữ liệu vận hành liên quan" });
    }

    // Dùng chung cho DevicesController.Delete và StationsController.Delete (xóa từng Device của trạm).
    // Xóa theo đúng thứ tự phụ thuộc:
    // PowerReports -> MaintenanceLogs -> BacklogTasks (không xóa chính Device, gọi ở nơi khác).
    internal static async Task CascadeDeleteDeviceData(StationOpDbContext context, int deviceId)
    {
        var partners = await context.DevicePartners
            .Where(link => link.DeviceId == deviceId)
            .ToListAsync();
        context.DevicePartners.RemoveRange(partners);

        var reports = await context.PowerReports.Where(r => r.DeviceId == deviceId).ToListAsync();
        context.PowerReports.RemoveRange(reports);

        var logs = await context.MaintenanceLogs.Where(l => l.DeviceId == deviceId).ToListAsync();
        context.MaintenanceLogs.RemoveRange(logs);

        var backlogs = await context.BacklogTasks.Where(t => t.DeviceId == deviceId).ToListAsync();
        context.BacklogTasks.RemoveRange(backlogs);

        await context.SaveChangesAsync();
    }
}
