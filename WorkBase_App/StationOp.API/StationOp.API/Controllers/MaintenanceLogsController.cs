using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using StationOp.API.Data;
using StationOp.API.Models;
using System;
using System.IO;
using System.Linq;
using System.Threading.Tasks;

public class MaintenanceLogRequest
{
    public int DeviceId { get; set; }
    public string ActionType { get; set; } = ""; // "HOAN_THANH" hoặc "CHO_XU_LY"
    public string? Note { get; set; }
    public int CreatedBy { get; set; }
    public IFormFile? ImageBefore { get; set; }
    public IFormFile? ImageAfter { get; set; }
}

[ApiController]
[Route("api/[controller]")]
[Authorize]
public class MaintenanceLogsController : ControllerBase
{
    private readonly StationOpDbContext _context;

    public MaintenanceLogsController(StationOpDbContext context)
    {
        _context = context;
    }

    [HttpPost]
    public async Task<IActionResult> Create(MaintenanceLogRequest request) // KHÔNG gắn [FromForm] ở đây
    {
        var device = _context.Devices.FirstOrDefault(d => d.DeviceId == request.DeviceId);
        if (device == null)
            return NotFound(new { message = "Không tìm thấy thiết bị" });

        // ==== Ràng buộc theo Business Rule đã thiết kế ====
        if (request.ActionType == "CHO_XU_LY" && string.IsNullOrWhiteSpace(request.Note))
            return BadRequest(new { message = "Bắt buộc nhập lý do chưa thể sửa chữa" });

        if (request.ActionType == "HOAN_THANH" && (request.ImageAfter == null || request.ImageAfter.Length == 0))
            return BadRequest(new { message = "Bắt buộc có ảnh sau khi hoàn thành" });

        // ==== Lưu ảnh (nếu có) ====
        var now = DateTime.Now;
        string? pathBefore = null, pathAfter = null;
        var folder = Path.Combine("wwwroot", "uploads", "maintenance", now.Year.ToString(), now.Month.ToString(), request.DeviceId.ToString());
        Directory.CreateDirectory(folder);

        if (request.ImageBefore != null && request.ImageBefore.Length > 0)
            pathBefore = await SaveImage(request.ImageBefore, folder, "before");
        if (request.ImageAfter != null && request.ImageAfter.Length > 0)
            pathAfter = await SaveImage(request.ImageAfter, folder, "after");

        // ==== Ghi log ====
        var log = new MaintenanceLog
        {
            DeviceId = request.DeviceId,
            ActionType = request.ActionType,
            ImagePathBefore = pathBefore,
            ImagePathAfter = pathAfter,
            Note = request.Note,
            UpdatedAt = now,
            CreatedBy = request.CreatedBy
        };
        _context.MaintenanceLogs.Add(log);

        // ==== Rẽ nhánh nghiệp vụ ====
        if (request.ActionType == "HOAN_THANH")
        {
            device.Status = "Hoạt động tốt";
            var pendingTask = _context.BacklogTasks
                .OrderByDescending(t => t.CreatedAt)
                .FirstOrDefault(t => t.DeviceId == request.DeviceId &&
                    (t.Status == "Mới" || t.Status == "Tồn đọng" || t.Status == "Chờ xử lý"));
            if (pendingTask != null)
            {
                pendingTask.Status = "Hoàn thành";
                pendingTask.CompletedAt = now;
            }
        }
        else // CHO_XU_LY
        {
            device.Status = "Báo lỗi - Chờ xử lý";
            _context.BacklogTasks.Add(new BacklogTask
            {
                DeviceId = request.DeviceId,
                Reason = request.Note ?? string.Empty,
                Status = "Tồn đọng",
                TaskType = "Phát sinh",
                TaskSubtype = "Bảo dưỡng / sửa thiết bị",
                AssignedUserIds = request.CreatedBy.ToString(),
                AcceptedUserIds = request.CreatedBy.ToString(),
                CreatedByUserId = request.CreatedBy,
                CreatedAt = now
            });
        }

        _context.SaveChanges();

        return Ok(new { message = "Ghi nhận thành công", deviceStatus = device.Status });
    }

    private async Task<string> SaveImage(IFormFile file, string folder, string prefix)
    {
        var ext = Path.GetExtension(file.FileName).ToLower();
        if (ext != ".jpg" && ext != ".jpeg" && ext != ".png")
            throw new Exception("Chỉ chấp nhận file ảnh .jpg, .jpeg, .png");

        var fileName = $"{prefix}_{DateTime.Now:yyyyMMddHHmmss}{ext}";
        var fullPath = Path.Combine(folder, fileName);
        using var stream = new FileStream(fullPath, FileMode.Create);
        await file.CopyToAsync(stream);

        return fullPath.Replace("wwwroot", "").Replace("\\", "/");
    }
}
