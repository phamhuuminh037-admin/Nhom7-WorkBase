using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using StationOp.API.Data;
using StationOp.API.Models;
using System.Security.Claims;

namespace StationOp.API.Controllers;

public class PowerReportRequest
{
    public int StationId { get; set; }
    public int DeviceId { get; set; }
    public int TaskId { get; set; }
    public int OldIndex { get; set; }
    public int NewIndex { get; set; }
    public IFormFile? Image { get; set; }
}

[ApiController]
[Route("api/[controller]")]
[Authorize]
public class PowerReportsController : ControllerBase
{
    private readonly StationOpDbContext _context;
    public PowerReportsController(StationOpDbContext context) => _context = context;

    [HttpGet("latest/{stationId}/{deviceId}")]
    public IActionResult GetLatest(int stationId, int deviceId)
    {
        var last = _context.PowerReports
            .Where(r => r.StationId == stationId && r.DeviceId == deviceId)
            .OrderByDescending(r => r.ReportDate)
            .Select(r => new
            {
                oldIndex = r.NewIndex,
                oldImagePath = r.ImagePathMeter,
                reportId = r.ReportId,
                reportDate = r.ReportDate,
                lastTaskId = r.TaskId,
                confirmStatus = r.ConfirmStatus
            })
            .FirstOrDefault();
        if (last != null) return Ok(last);
        return Ok(new
        {
            oldIndex = 0,
            oldImagePath = (string?)null,
            reportId = (int?)null,
            reportDate = (DateTime?)null,
            lastTaskId = (int?)null,
            confirmStatus = (string?)null
        });
    }

    [HttpPost]
    public async Task<IActionResult> Create(PowerReportRequest request)
    {
        var userId = CurrentUserId();
        if (!userId.HasValue) return Forbid();
        var task = await _context.BacklogTasks.FirstOrDefaultAsync(t =>
            t.TaskId == request.TaskId &&
            t.DeviceId == request.DeviceId &&
            t.TaskType == "Định kỳ" &&
            t.TaskSubtype == "Chốt chỉ số điện" &&
            t.Status != "Hoàn thành");
        if (task == null)
            return BadRequest(new { message = "Không tìm thấy nhiệm vụ chốt điện đang xử lý cho đồng hồ này" });
        var assigned = ParseIds(task.AssignedUserIds);
        var accepted = ParseIds(task.AcceptedUserIds);
        if (!assigned.Contains(userId.Value) || !accepted.Contains(userId.Value))
            return StatusCode(StatusCodes.Status403Forbidden, new { message = "Chỉ nhân viên đã nhận nhiệm vụ mới được ghi số điện" });

        var meter = await _context.Devices.FirstOrDefaultAsync(d =>
            d.DeviceId == request.DeviceId &&
            d.StationId == request.StationId &&
            d.Category != null && d.Category.CategoryName == "Đồng hồ điện");
        if (meter == null)
            return BadRequest(new { message = "Đồng hồ không hợp lệ hoặc không thuộc trạm này" });
        if (request.NewIndex < request.OldIndex)
            return BadRequest(new { message = "Chỉ số mới phải lớn hơn hoặc bằng chỉ số cũ" });
        if (meter.MaxIndex.HasValue && request.NewIndex > meter.MaxIndex.Value)
            return BadRequest(new { message = $"Chỉ số vượt quá giới hạn tối đa ({meter.MaxIndex})" });
        if (request.Image == null || request.Image.Length == 0)
            return BadRequest(new { message = "Ảnh công tơ là bắt buộc" });

        var ext = Path.GetExtension(request.Image.FileName).ToLowerInvariant();
        if (ext is not ".jpg" and not ".jpeg" and not ".png")
            return BadRequest(new { message = "Chỉ chấp nhận file ảnh .jpg, .jpeg, .png" });

        var now = DateTime.Now;
        var folder = Path.Combine("wwwroot", "uploads", now.Year.ToString(), now.Month.ToString(), request.StationId.ToString());
        Directory.CreateDirectory(folder);
        var relativePath = $"/uploads/{now.Year}/{now.Month}/{request.StationId}/{Guid.NewGuid():N}{ext}";
        var fullPath = Path.Combine("wwwroot", relativePath.TrimStart('/').Replace('/', Path.DirectorySeparatorChar));
        await using (var stream = System.IO.File.Create(fullPath))
            await request.Image.CopyToAsync(stream);

        var report = new PowerReport
        {
            StationId = request.StationId,
            DeviceId = request.DeviceId,
            TaskId = task.TaskId,
            OldIndex = request.OldIndex,
            NewIndex = request.NewIndex,
            ReportDate = now,
            CreatedBy = userId.Value,
            ImagePathMeter = relativePath,
            ConfirmStatus = "Đã xác nhận"
        };
        _context.PowerReports.Add(report);
        task.Status = "Hoàn thành";
        task.CompletedAt = now;
        task.ReportedByUserId = userId.Value;
        task.ReportNote = $"Đã ghi chỉ số: {request.OldIndex} → {request.NewIndex} kWh.";
        await _context.SaveChangesAsync();
        return Ok(report);
    }

    [HttpPut("{id}")]
    public async Task<IActionResult> Update(int id, PowerReportRequest request)
    {
        var report = await _context.PowerReports.FindAsync(id);
        if (report == null) return NotFound(new { message = "Không tìm thấy báo cáo chỉ số" });
        var userId = CurrentUserId();
        if (!userId.HasValue || report.CreatedBy != userId.Value) return Forbid();
        if (request.Image == null || request.Image.Length == 0)
            return BadRequest(new { message = "Ảnh công tơ là bắt buộc" });
        if (request.NewIndex < request.OldIndex)
            return BadRequest(new { message = "Chỉ số mới phải lớn hơn hoặc bằng chỉ số cũ" });
        var meter = await _context.Devices.FindAsync(report.DeviceId);
        if (meter?.MaxIndex is int max && request.NewIndex > max)
            return BadRequest(new { message = $"Chỉ số vượt quá giới hạn tối đa ({max})" });
        var oldFullPath = Path.Combine("wwwroot", report.ImagePathMeter.TrimStart('/').Replace('/', Path.DirectorySeparatorChar));
        if (System.IO.File.Exists(oldFullPath)) System.IO.File.Delete(oldFullPath);
        var now = DateTime.Now;
        var folder = Path.Combine("wwwroot", "uploads", now.Year.ToString(), now.Month.ToString(), report.StationId.ToString());
        Directory.CreateDirectory(folder);
        var relativePath = $"/uploads/{now.Year}/{now.Month}/{report.StationId}/{Guid.NewGuid():N}{Path.GetExtension(request.Image.FileName).ToLowerInvariant()}";
        var fullPath = Path.Combine("wwwroot", relativePath.TrimStart('/').Replace('/', Path.DirectorySeparatorChar));
        await using (var stream = System.IO.File.Create(fullPath))
            await request.Image.CopyToAsync(stream);
        report.OldIndex = request.OldIndex;
        report.NewIndex = request.NewIndex;
        report.ImagePathMeter = relativePath;
        report.ReportDate = now;
        report.ConfirmStatus = "Đã xác nhận";
        await _context.SaveChangesAsync();
        return Ok(report);
    }

    private static List<int> ParseIds(string? value) =>
        string.IsNullOrWhiteSpace(value) ? [] :
            value.Split(',', StringSplitOptions.RemoveEmptyEntries)
                .Select(x => int.TryParse(x, out var id) ? id : 0)
                .Where(x => x > 0).ToList();

    private int? CurrentUserId()
    {
        var value = User.FindFirst(ClaimTypes.NameIdentifier)?.Value;
        return int.TryParse(value, out var id) ? id : null;
    }
}
