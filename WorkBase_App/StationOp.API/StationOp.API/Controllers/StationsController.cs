using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using StationOp.API.Data;
using StationOp.API.Models;

namespace StationOp.API.Controllers;

public class StationRequest
{
    public string? StationCode { get; set; }
    public string StationName { get; set; } = null!;
    public string? WardCode { get; set; }
    public string? WardName { get; set; }
    public string? Address { get; set; }
    public string? GpsCoordinates { get; set; }
}

[ApiController]
[Route("api/[controller]")]
[Authorize]
public class StationsController : ControllerBase
{
    private readonly StationOpDbContext _context;

    public StationsController(StationOpDbContext context)
    {
        _context = context;
    }

    // Trả thêm các field tính động mà Flutter/Web đang cần, không có sẵn trong DB:
    // - hasWarning/isCompleted/statusLabel: trạm có BacklogTask "Chờ xử lý" hay không.
    // - hasBillingAlert (MỚI): trạm có kỳ ghi số điện sắp hết hạn (≤5 ngày, đúng ngưỡng
    //   đang dùng ở DashboardController.periodsEndingSoon) HOẶC có báo cáo đang ở trạng
    //   thái "Yêu cầu chụp lại" (đúng chuỗi ConfirmStatus đã chốt) — dùng cho badge cảnh
    //   báo kỳ chốt điện/chụp lại bên Flutter, song song với hasWarning (cảnh báo sự cố).
    [HttpGet]
    public async Task<IActionResult> GetStations()
    {
        var stations = await _context.Stations
            .AsNoTracking()
            .OrderBy(s => s.StationCode)
            .Select(s => new
            {
                s.StationId,
                s.StationCode,
                s.WardCode,
                s.WardName,
                s.StationName,
                s.Address,
                s.GpsCoordinates,
                s.CreatedAt,
                hasWarning = _context.BacklogTasks.Any(t => (t.Status == "Mới" || t.Status == "Tồn đọng" || t.Status == "Chờ xử lý") && t.Device != null && t.Device.StationId == s.StationId),
                isCompleted = !_context.BacklogTasks.Any(t => (t.Status == "Mới" || t.Status == "Tồn đọng" || t.Status == "Chờ xử lý") && t.Device != null && t.Device.StationId == s.StationId),
                // Chuỗi hiển thị cho cột "Trạng Thái" bên Web/Admin (QuanLyTram.jsx). Đặt tên
                // KHÁC "status" có chủ đích: Station.fromJson (Flutter) ưu tiên đọc đúng key
                // "status" trước "isCompleted" trong chuỗi ?? — nếu trùng tên, chuỗi tiếng Việt
                // ở đây sẽ không khớp danh sách từ khóa "completed/hoàn thành/true/..." mà
                // Flutter đang so khớp, làm hỏng lại đúng chỗ vừa sửa cho Flutter.
                statusLabel = _context.BacklogTasks.Any(t => (t.Status == "Mới" || t.Status == "Tồn đọng" || t.Status == "Chờ xử lý") && t.Device != null && t.Device.StationId == s.StationId)
                    ? "Cần xử lý"
                    : "Hoạt động tốt",
                hasBillingAlert = _context.BacklogTasks.Any(t =>
                    t.Device != null &&
                    t.Device.StationId == s.StationId &&
                    t.TaskType == "Định kỳ" &&
                    t.TaskSubtype == "Chốt chỉ số điện" &&
                    t.Status != "Hoàn thành")
            })
            .ToListAsync();

        return Ok(stations);
    }

    [HttpGet("{id}")]
    public async Task<ActionResult<Station>> GetStation(int id)
    {
        var station = await _context.Stations
            .AsNoTracking()
            .FirstOrDefaultAsync(s => s.StationId == id);

        if (station == null) return NotFound(new { message = "Không tìm thấy trạm" });
        return station;
    }

    // Dùng bởi Flutter (electricity_report_screen.dart -> ApiService.getMeters):
    // chỉ trả về các thiết bị loại "Đồng hồ điện" (CategoryId = 5) của trạm này,
    // đúng field mà Flutter đang đọc trực tiếp qua Map: deviceId, serialNumber, maxIndex.
    [HttpGet("{id}/meters")]
    public async Task<IActionResult> GetMeters(int id)
    {
        var stationExists = await _context.Stations.AnyAsync(s => s.StationId == id);
        if (!stationExists) return NotFound(new { message = "Không tìm thấy trạm" });

        var userId = CurrentUserId();
        var meters = await _context.Devices
            .Where(d => d.StationId == id && d.Category != null && d.Category.CategoryName == "Đồng hồ điện")
            .Select(d => new
            {
                d.DeviceId,
                d.DeviceName,
                d.Status,
                d.SerialNumber,
                d.MaxIndex,
                activeTask = _context.BacklogTasks
                    .Where(t => t.DeviceId == d.DeviceId &&
                        t.TaskType == "Định kỳ" &&
                        t.TaskSubtype == "Chốt chỉ số điện" &&
                        t.Status != "Hoàn thành")
                    .OrderByDescending(t => t.CreatedAt)
                    .Select(t => new
                    {
                        t.TaskId,
                        t.Status,
                        t.DueAt,
                        AssignedUserIds = t.AssignedUserIds,
                        AcceptedUserIds = t.AcceptedUserIds
                    })
                    .FirstOrDefault()
            })
            .ToListAsync();

        return Ok(meters.Select(m => new
        {
            m.DeviceId, m.DeviceName, m.Status, m.SerialNumber, m.MaxIndex,
            needsReading = m.activeTask != null,
            taskId = m.activeTask?.TaskId,
            taskStatus = m.activeTask?.Status,
            dueAt = m.activeTask?.DueAt,
            canSubmit = userId.HasValue &&
                m.activeTask != null &&
                ParseIds(m.activeTask.AssignedUserIds).Contains(userId.Value) &&
                ParseIds(m.activeTask.AcceptedUserIds).Contains(userId.Value)
        }));
    }

    // Dùng bởi Flutter (station_history_screen.dart -> ApiService.getStationHistory):
    // gộp PowerReports + MaintenanceLogs của trạm thành 1 danh sách "lịch sử vận hành",
    // đúng field Flutter đang đọc: type ('power'/'maintenance'), title, content, date.
    [HttpGet("{id}/history")]
    public async Task<IActionResult> GetHistory(int id)
    {
        var stationExists = await _context.Stations.AnyAsync(s => s.StationId == id);
        if (!stationExists) return NotFound(new { message = "Không tìm thấy trạm" });

        // Không dùng navigation property "Device" trên PowerReport/MaintenanceLog (chưa
        // xác nhận có tồn tại trên Model) — join thủ công qua DeviceId, giống cách các
        // Controller khác trong project đang làm (VD PowerReportsCTL.cs, MaintenanceLogsController.cs).
        var powerItems = await (
            from r in _context.PowerReports
            where r.StationId == id
            join d in _context.Devices on r.DeviceId equals d.DeviceId into dj
            from d in dj.DefaultIfEmpty()
            select new
            {
                type = "power",
                title = "Báo cáo số điện" + (d != null ? " — " + d.DeviceName : ""),
                content = "Chỉ số: " + r.OldIndex + " → " + r.NewIndex + " (" + r.ConfirmStatus + ")",
                date = r.ReportDate
            }
        ).ToListAsync();

        var maintenanceItems = await (
            from l in _context.MaintenanceLogs
            join d in _context.Devices on l.DeviceId equals d.DeviceId into dj
            from d in dj.DefaultIfEmpty()
            where d != null && d.StationId == id
            select new
            {
                type = "maintenance",
                title = (l.ActionType == "HOAN_THANH" ? "Đã khắc phục sự cố" : "Báo cáo sự cố")
                    + (d != null ? " — " + d.DeviceName : ""),
                content = l.Note ?? "",
                date = l.UpdatedAt
            }
        ).ToListAsync();

        var combined = powerItems
            .Cast<object>()
            .Concat(maintenanceItems.Cast<object>())
            .ToList();

        return Ok(combined);
    }

    // Dùng bởi Flutter (station_detail_screen.dart + device_maintenance_screen.dart qua
    // ApiService.getDevicesByStation): trả đúng 4 field mà Device.fromJson (models/device.dart)
    // đang đọc — deviceId, deviceName, status, hasPendingTask. hasPendingTask không có sẵn
    // trong DB, tính = true nếu thiết bị đang có BacklogTask ở trạng thái "Chờ xử lý".
    [HttpGet("{id}/devices")]
    public async Task<IActionResult> GetDevicesByStation(int id)
    {
        var stationExists = await _context.Stations.AnyAsync(s => s.StationId == id);
        if (!stationExists) return NotFound(new { message = "Không tìm thấy trạm" });

        var devices = await _context.Devices
            .Where(d => d.StationId == id)
            .Select(d => new
            {
                d.DeviceId,
                d.DeviceName,
                d.Status,
                d.CategoryId,
                CategoryName = d.Category != null ? d.Category.CategoryName : null,
                d.SerialNumber,
                d.MaxIndex,
                CarrierId = _context.DevicePartners
                    .Where(c => c.DeviceId == d.DeviceId)
                    .Select(c => (int?)c.CarrierId)
                    .FirstOrDefault(),
                CarrierName = _context.DevicePartners
                    .Where(c => c.DeviceId == d.DeviceId)
                    .Select(c => c.Carrier.CarrierName)
                    .FirstOrDefault(),
                CarrierStationCode = _context.DevicePartners
                    .Where(c => c.DeviceId == d.DeviceId)
                    .Select(c => c.CarrierStationCode)
                    .FirstOrDefault(),
                hasPendingTask = _context.BacklogTasks.Any(t => t.DeviceId == d.DeviceId && (t.Status == "Mới" || t.Status == "Tồn đọng" || t.Status == "Chờ xử lý"))
            })
            .ToListAsync();

        return Ok(devices);
    }

    // MỚI: chi tiết cảnh báo kỳ chốt điện/yêu cầu chụp lại theo từng đồng hồ của trạm —
    // dùng cho Flutter (màn Chi tiết trạm) hiển thị panel cảnh báo riêng, song song panel
    // "sự cố thiết bị" đang có. Tái dùng đúng ngưỡng/logic đã chạy tốt bên Web:
    // - ending_soon: kỳ ghi đang active, còn ≤5 ngày (đúng ngưỡng DashboardController)
    // - retake_required: báo cáo đang ở ConfirmStatus "Yêu cầu chụp lại"
    [HttpGet("{id}/billing-alerts")]
    public async Task<IActionResult> GetBillingAlerts(int id)
    {
        var stationExists = await _context.Stations.AnyAsync(s => s.StationId == id);
        if (!stationExists) return NotFound(new { message = "Không tìm thấy trạm" });

        var assignedMeterTasks = await _context.BacklogTasks
            .Where(t => t.Device != null && t.Device.StationId == id &&
                t.TaskType == "Định kỳ" &&
                t.TaskSubtype == "Chốt chỉ số điện" &&
                t.Status != "Hoàn thành")
            .Select(t => new
            {
                t.TaskId, t.DeviceId, DeviceName = t.Device!.DeviceName,
                t.Status, t.DueAt
            })
            .ToListAsync();

        var alerts = new List<object>();

        foreach (var task in assignedMeterTasks)
        {
            alerts.Add(new
            {
                type = "meter_task",
                taskId = task.TaskId,
                deviceId = task.DeviceId,
                deviceName = task.DeviceName,
                message = task.Status == "Mới"
                    ? "Yêu cầu ghi số điện"
                    : $"Nhiệm vụ chốt điện đang {task.Status.ToLowerInvariant()}"
            });
        }

        return Ok(alerts);
    }

    [HttpPost]
    public async Task<IActionResult> Create(StationRequest request)
    {
        if (string.IsNullOrWhiteSpace(request.StationName))
            return BadRequest(new { message = "Tên trạm là bắt buộc" });
        var stationCode = request.StationCode?.Trim();
        if (!string.IsNullOrWhiteSpace(stationCode) &&
            await _context.Stations.AnyAsync(s => s.StationCode == stationCode))
            return BadRequest(new { message = "Mã trạm đã tồn tại" });

        var station = new Station
        {
            StationCode = stationCode,
            StationName = request.StationName.Trim(),
            WardCode = request.WardCode,
            WardName = request.WardName,
            Address = request.Address,
            GpsCoordinates = request.GpsCoordinates,
            CreatedAt = DateTime.Now
        };
        _context.Stations.Add(station);
        await _context.SaveChangesAsync();
        return Ok(station);
    }

    [HttpPut("{id}")]
    public async Task<IActionResult> Update(int id, StationRequest request)
    {
        var station = await _context.Stations.FirstOrDefaultAsync(s => s.StationId == id);
        if (station == null) return NotFound(new { message = "Không tìm thấy trạm" });

        if (string.IsNullOrWhiteSpace(request.StationName))
            return BadRequest(new { message = "Tên trạm là bắt buộc" });
        var stationCode = request.StationCode?.Trim();
        if (!string.IsNullOrWhiteSpace(stationCode) &&
            await _context.Stations.AnyAsync(s =>
                s.StationId != id && s.StationCode == stationCode))
            return BadRequest(new { message = "Mã trạm đã tồn tại" });

        station.StationCode = stationCode;
        station.StationName = request.StationName.Trim();
        station.WardCode = request.WardCode;
        station.WardName = request.WardName;
        station.Address = request.Address;
        station.GpsCoordinates = request.GpsCoordinates;

        await _context.SaveChangesAsync();
        return Ok(station);
    }

    [HttpDelete("{id}")]
    public async Task<IActionResult> Delete(int id)
    {
        var station = await _context.Stations.FirstOrDefaultAsync(s => s.StationId == id);
        if (station == null) return NotFound(new { message = "Không tìm thấy trạm" });

        // 1) Xóa cascade từng thiết bị của trạm (dùng lại đúng logic của DevicesController)
        var deviceIds = await _context.Devices.Where(d => d.StationId == id).Select(d => d.DeviceId).ToListAsync();
        foreach (var deviceId in deviceIds)
        {
            await DevicesController.CascadeDeleteDeviceData(_context, deviceId);
        }
        var devices = await _context.Devices.Where(d => d.StationId == id).ToListAsync();
        _context.Devices.RemoveRange(devices);

        // 2) Xóa PowerReports/DevicePartners còn gắn trực tiếp StationId.
        var directReports = await _context.PowerReports.Where(r => r.StationId == id).ToListAsync();
        _context.PowerReports.RemoveRange(directReports);

        var directPartners = await _context.DevicePartners
            .Where(link => link.StationId == id)
            .ToListAsync();
        _context.DevicePartners.RemoveRange(directPartners);

        _context.Stations.Remove(station);
        await _context.SaveChangesAsync();
        return Ok(new { message = "Đã xóa trạm và toàn bộ dữ liệu liên quan" });
    }

    private static List<int> ParseIds(string? value) =>
        string.IsNullOrWhiteSpace(value) ? [] :
            value.Split(',', StringSplitOptions.RemoveEmptyEntries)
                .Select(x => int.TryParse(x, out var id) ? id : 0)
                .Where(x => x > 0).ToList();

    private int? CurrentUserId()
    {
        var value = User.FindFirst(System.Security.Claims.ClaimTypes.NameIdentifier)?.Value;
        return int.TryParse(value, out var id) ? id : null;
    }
}
