using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using StationOp.API.Data;
using StationOp.API.Models;
using System;
using System.Linq;
using System.Security.Claims;

public class BacklogTaskRequest
{
    public int? DeviceId { get; set; }
    public bool ClearDeviceId { get; set; }
    public string? Location { get; set; }
    public string? Reason { get; set; }
    public string? Status { get; set; } // mặc định "Chờ xử lý" nếu bỏ trống khi tạo mới
    public DateTime? CompletedAt { get; set; }
    public string? TaskType { get; set; }
    public string? TaskSubtype { get; set; }
    public DateTime? DueAt { get; set; }
    public bool ClearDueAt { get; set; }
    public int? CarrierId { get; set; }
    public bool ClearCarrierId { get; set; }
    public List<int>? AssignedUserIds { get; set; }
    public string? ReportNote { get; set; }
    public int? ReportedByUserId { get; set; }
    public int? EquipmentId { get; set; }
    public bool ClearEquipmentId { get; set; }
    public string? ConsumablesNote { get; set; }
}

[ApiController]
[Route("api/[controller]")]
[Authorize]
public class BacklogTasksController : ControllerBase
{
    private readonly StationOpDbContext _context;

    public BacklogTasksController(StationOpDbContext context)
    {
        _context = context;
    }

    [HttpGet]
    public IActionResult GetAll()
    {
        var list = _context.BacklogTasks
            .Include(t => t.Device)
                .ThenInclude(d => d!.Station)
            .OrderByDescending(t => t.CreatedAt)
            .Select(t => new
            {
                t.TaskId,
                t.DeviceId,
                DeviceName = t.Device == null ? null : t.Device.DeviceName,
                t.Location,
                t.Reason,
                t.Status,
                t.TaskType,
                t.TaskSubtype,
                t.CreatedByUserId,
                AcceptedUserIds = ParseAssignedUsers(t.AcceptedUserIds),
                StationId = t.Device == null ? (int?)null : t.Device.StationId,
                StationCode = t.Device == null || t.Device.Station == null ? null : t.Device.Station.StationCode,
                StationName = t.Device == null || t.Device.Station == null ? null : t.Device.Station.StationName,
                t.DueAt,
                t.CarrierId,
                AssignedUserIds = ParseAssignedUsers(t.AssignedUserIds),
                t.ReportNote,
                t.ReportedByUserId,
                t.CreatedAt,
                t.CompletedAt,
                t.EquipmentId,
                EquipmentName = t.Equipment == null ? null : t.Equipment.EquipmentName,
                t.ConsumablesNote
            })
            .ToList();
        return Ok(list);
    }

    [HttpGet("{id}")]
    public IActionResult GetById(int id)
    {
        var t = _context.BacklogTasks
            .Include(x => x.Device)
                .ThenInclude(d => d!.Station)
            .FirstOrDefault(x => x.TaskId == id);
        if (t == null) return NotFound(new { message = "Không tìm thấy công việc tồn đọng" });
        return Ok(new
        {
            t.TaskId, t.DeviceId, DeviceName = t.Device?.DeviceName,
            t.Location,
            t.Reason, t.Status, t.TaskType, t.TaskSubtype, t.CreatedByUserId,
            AcceptedUserIds = ParseAssignedUsers(t.AcceptedUserIds),
            t.DueAt, t.CarrierId,
            StationId = t.Device?.StationId,
            StationCode = t.Device?.Station?.StationCode,
            StationName = t.Device?.Station?.StationName,
            AssignedUserIds = ParseAssignedUsers(t.AssignedUserIds),
            t.ReportNote, t.ReportedByUserId, t.CreatedAt, t.CompletedAt,
            t.EquipmentId, EquipmentName = t.Equipment?.EquipmentName, t.ConsumablesNote
        });
    }

    [HttpPost]
    public IActionResult Create(BacklogTaskRequest request)
    {
        if (request.DeviceId.HasValue && !_context.Devices.Any(d => d.DeviceId == request.DeviceId.Value))
            return NotFound(new { message = "Không tìm thấy thiết bị" });

        if (request.TaskType == "Định kỳ" && request.TaskSubtype != "Chốt chỉ số điện" &&
            request.TaskSubtype != "Bảo dưỡng / sửa thiết bị")
            return BadRequest(new { message = "Nhiệm vụ định kỳ cần chọn loại công việc" });
        if (request.TaskType == "Định kỳ" && !request.DeviceId.HasValue)
            return BadRequest(new { message = "Nhiệm vụ định kỳ phải gắn với trạm và thiết bị" });

        if (request.CarrierId.HasValue && !_context.Carriers.Any(c => c.CarrierId == request.CarrierId))
            return BadRequest(new { message = "Nhà mạng/đối tác không tồn tại" });
        if (request.EquipmentId.HasValue && !_context.CompanyEquipment.Any(e => e.EquipmentId == request.EquipmentId))
            return BadRequest(new { message = "Thiết bị công ty không tồn tại" });

        var task = new BacklogTask
        {
            DeviceId = request.DeviceId,
            Location = request.Location?.Trim(),
            Reason = request.Reason?.Trim() ?? "Nhiệm vụ mới",
            Status = "Mới",
            TaskType = NormalizeTaskType(request.TaskType),
            TaskSubtype = request.TaskSubtype?.Trim(),
            CreatedByUserId = CurrentUserId(),
            DueAt = request.DueAt,
            CarrierId = request.CarrierId,
            AssignedUserIds = SerializeAssignedUsers(request.AssignedUserIds),
            EquipmentId = request.EquipmentId,
            ConsumablesNote = request.ConsumablesNote?.Trim(),
            CreatedAt = DateTime.Now,
            CompletedAt = request.CompletedAt
        };
        _context.BacklogTasks.Add(task);
        _context.SaveChanges();

        return Ok(task);
    }

    [HttpPut("{id}")]
    public IActionResult Update(int id, BacklogTaskRequest request)
    {
        var task = _context.BacklogTasks.FirstOrDefault(t => t.TaskId == id);
        if (task == null) return NotFound(new { message = "Không tìm thấy công việc tồn đọng" });

        if (request.ReportNote != null || request.Status != null || request.CompletedAt.HasValue)
        {
            var reportingUserId = CurrentUserId();
            var assigned = ParseAssignedUsers(task.AssignedUserIds);
            var accepted = ParseAssignedUsers(task.AcceptedUserIds);
            if (!reportingUserId.HasValue ||
                !assigned.Contains(reportingUserId.Value) ||
                !accepted.Contains(reportingUserId.Value))
                return Forbid();
        }

        var editingAssignment = request.DeviceId.HasValue || request.ClearDeviceId ||
                                request.Reason != null || request.TaskType != null ||
                                request.TaskSubtype != null || request.DueAt.HasValue ||
                                request.ClearDueAt || request.CarrierId.HasValue ||
                                request.ClearCarrierId || request.Location != null ||
                                request.AssignedUserIds != null || request.EquipmentId.HasValue ||
                                request.ClearEquipmentId;
        if (!string.IsNullOrWhiteSpace(request.Reason)) task.Reason = request.Reason;
        if (!string.IsNullOrWhiteSpace(request.Status)) task.Status = request.Status;
        if (!string.IsNullOrWhiteSpace(request.TaskType)) task.TaskType = NormalizeTaskType(request.TaskType);
        if (request.TaskSubtype != null) task.TaskSubtype = request.TaskSubtype.Trim();
        if (request.DueAt.HasValue) task.DueAt = request.DueAt;
        if (request.CarrierId.HasValue) task.CarrierId = request.CarrierId;
        if (request.DeviceId.HasValue) task.DeviceId = request.DeviceId;
        if (request.ClearDeviceId) task.DeviceId = null;
        if (request.ClearDueAt) task.DueAt = null;
        if (request.ClearCarrierId) task.CarrierId = null;
        if (request.EquipmentId.HasValue) task.EquipmentId = request.EquipmentId;
        if (request.ClearEquipmentId) task.EquipmentId = null;
        if (request.ConsumablesNote != null) task.ConsumablesNote = request.ConsumablesNote.Trim();
        if (request.Location != null) task.Location = request.Location.Trim();
        if (request.AssignedUserIds != null) task.AssignedUserIds = SerializeAssignedUsers(request.AssignedUserIds);
        if (editingAssignment && request.ReportNote == null && request.Status == null)
        {
            task.Status = "Mới";
            task.AcceptedUserIds = null;
        }
        if (request.ReportNote != null) task.ReportNote = request.ReportNote.Trim();
        if (request.ReportedByUserId.HasValue)
            task.ReportedByUserId = request.ReportedByUserId;
        else if (!string.IsNullOrWhiteSpace(request.ReportNote))
        {
            var claim = User.FindFirst(ClaimTypes.NameIdentifier)?.Value;
            if (int.TryParse(claim, out var currentUserId)) task.ReportedByUserId = currentUserId;
        }

        if (request.CompletedAt.HasValue) task.CompletedAt = request.CompletedAt;

        _context.SaveChanges();

        return Ok(task);
    }

    [HttpPut("{id}/accept")]
    public IActionResult Accept(int id)
    {
        var task = _context.BacklogTasks.FirstOrDefault(t => t.TaskId == id);
        if (task == null) return NotFound(new { message = "Không tìm thấy nhiệm vụ" });
        var userId = CurrentUserId();
        if (!userId.HasValue) return Forbid();

        var assigned = ParseAssignedUsers(task.AssignedUserIds);
        if (assigned.Count == 0 || !assigned.Contains(userId.Value))
            return Forbid();

        var accepted = ParseAssignedUsers(task.AcceptedUserIds);
        if (!accepted.Contains(userId.Value)) accepted.Add(userId.Value);
        task.AcceptedUserIds = string.Join(',', accepted);
        task.Status = "Tồn đọng";
        _context.SaveChanges();
        return Ok(new { message = "Đã xác nhận nhận nhiệm vụ", acceptedUserIds = accepted, task.Status });
    }

    [HttpDelete("{id}")]
    [Authorize(Roles = "Admin")]
    public IActionResult Delete(int id)
    {
        var task = _context.BacklogTasks.FirstOrDefault(t => t.TaskId == id);
        if (task == null) return NotFound(new { message = "Không tìm thấy công việc tồn đọng" });

        _context.BacklogTasks.Remove(task);
        _context.SaveChanges();

        return Ok(new { message = "Đã xóa công việc tồn đọng" });
    }

    private static string NormalizeTaskType(string? value) =>
        value == "Định kỳ" || value == "Tồn đọng" ? value : "Phát sinh";

    private static string? SerializeAssignedUsers(List<int>? ids) =>
        ids == null ? null : string.Join(',', ids.Distinct().Where(id => id > 0));

    private static List<int> ParseAssignedUsers(string? ids) =>
        string.IsNullOrWhiteSpace(ids)
            ? new List<int>()
            : ids.Split(',', StringSplitOptions.RemoveEmptyEntries)
                .Select(value => int.TryParse(value, out var id) ? id : 0)
                .Where(id => id > 0)
                .ToList();

    private int? CurrentUserId()
    {
        var claim = User.FindFirst(ClaimTypes.NameIdentifier)?.Value;
        return int.TryParse(claim, out var id) ? id : null;
    }
}
