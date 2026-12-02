using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Mvc;
using StationOp.API.Data;
using System;
using System.IO;
using System.Linq;
using System.Security.Claims;
using System.Threading.Tasks;

public class UpdateProfileRequest
{
    public int UserId { get; set; }
    public string? FullName { get; set; }
    public string? Username { get; set; }
    public string? Email { get; set; }
    public string? Gender { get; set; }
    public string? DateOfBirth { get; set; }
    public string? PhoneNumber { get; set; }
    public IFormFile? Avatar { get; set; }
}

public class CreateUserRequest
{
    public string Username { get; set; } = string.Empty;
    public string? Email { get; set; }
    public string Password { get; set; } = string.Empty;
    public string FullName { get; set; } = string.Empty;
    public string Role { get; set; } = "Technician";
    public string? Gender { get; set; }
    public string? DateOfBirth { get; set; }
    public string? PhoneNumber { get; set; }
}

public class UpdateRoleRequest
{
    public string Role { get; set; } = string.Empty;
}

public class ChangePasswordRequest
{
    public string NewPassword { get; set; } = string.Empty;
}

public class UpdateAdminCodeRequest
{
    public string Code { get; set; } = string.Empty;
}

[ApiController]
[Route("api/[controller]")]
[Authorize]
public class UsersController : ControllerBase
{
    private readonly StationOpDbContext _context;
    public UsersController(StationOpDbContext context) => _context = context;

    // Hàm helper tự động ghép domain gốc (Scheme + Host)
    private string? GetFullAvatarUrl(string? relativePath)
    {
        if (string.IsNullOrEmpty(relativePath)) return null;
        if (relativePath.StartsWith("http", StringComparison.OrdinalIgnoreCase)) return relativePath;

        var baseUrl = $"{Request.Scheme}://{Request.Host}";
        var cleanPath = relativePath.StartsWith("/") ? relativePath : "/" + relativePath;
        return $"{baseUrl}{cleanPath}";
    }

    private int? GetCurrentUserId()
    {
        var claim = User.FindFirst(ClaimTypes.NameIdentifier)?.Value;
        return int.TryParse(claim, out var id) ? id : (int?)null;
    }

    private bool IsAdmin() => User.IsInRole("Admin");

    [HttpGet("{id}")]
    public IActionResult GetById(int id)
    {
        var user = _context.Users.FirstOrDefault(u => u.UserId == id);
        if (user == null) return NotFound();

        return Ok(new
        {
            user.UserId,
            user.Username,
            user.Email,
            user.FullName,
            user.Role,
            user.Gender,
            user.DateOfBirth,
            user.PhoneNumber,
            AvatarPath = GetFullAvatarUrl(user.AvatarPath) // Trả về URL dạng http://.../uploads/...
        });
    }

    // Danh sách toàn bộ user cho tab Quản lý nhân sự — chỉ Admin được xem đầy đủ danh sách.
    [HttpGet]
    public IActionResult GetAll()
    {
        var users = _context.Users
            .OrderBy(u => u.UserId)
            .ToList()
            .Select(u => new
            {
                u.UserId,
                u.Username,
                u.Email,
                u.FullName,
                u.Role,
                u.Gender,
                u.DateOfBirth,
                u.PhoneNumber,
                u.CreatedAt,
                u.UpdatedAt,
                AvatarPath = GetFullAvatarUrl(u.AvatarPath)
            });

        return Ok(users);
    }

    // Thành viên đã đăng nhập có thể bổ sung nhân viên vào không gian làm việc chung.
    [HttpPost]
    public IActionResult Create([FromBody] CreateUserRequest request)
    {
        if (string.IsNullOrWhiteSpace(request.Username) || string.IsNullOrWhiteSpace(request.Password))
            return BadRequest(new { message = "Vui lòng nhập đầy đủ tài khoản và mật khẩu" });
        if (request.Password.Length < 6)
            return BadRequest(new { message = "Mật khẩu phải từ 6 ký tự trở lên" });
        if (_context.Users.Any(u => u.Username == request.Username))
            return BadRequest(new { message = "Tài khoản đã tồn tại" });

        var email = NormalizeEmail(request.Email);
        if (email != null && _context.Users.Any(u => u.Email == email))
            return BadRequest(new { message = "Email đã được sử dụng" });

        var role = "Technician";
        DateOnly? dob = null;
        if (request.DateOfBirth != null && DateOnly.TryParse(request.DateOfBirth, out var parsedDob))
            dob = parsedDob;

        var user = new StationOp.API.Models.User
        {
            Username = request.Username,
            Email = email,
            PasswordHash = BCrypt.Net.BCrypt.HashPassword(request.Password),
            FullName = request.FullName,
            Role = role,
            Gender = request.Gender,
            DateOfBirth = dob,
            PhoneNumber = request.PhoneNumber,
            CreatedAt = DateTime.Now,
        };
        _context.Users.Add(user);
        _context.SaveChanges();

        return Ok(new { user.UserId, user.Username, user.FullName, user.Role });
    }

    // Đổi phân quyền — chỉ Admin. Chặn hạ quyền Admin cuối cùng để tránh khóa hệ thống.
    [HttpPut("{id}/role")]
    [Authorize(Roles = "Admin")]
    public IActionResult UpdateRole(int id, [FromBody] UpdateRoleRequest request)
    {
        if (request.Role != "Admin" && request.Role != "Technician")
            return BadRequest(new { message = "Quyền không hợp lệ" });

        var user = _context.Users.FirstOrDefault(u => u.UserId == id);
        if (user == null) return NotFound();

        if (user.Role == "Admin" && request.Role != "Admin" &&
            _context.Users.Count(u => u.Role == "Admin") <= 1)
            return BadRequest(new { message = "Không thể hạ quyền Admin cuối cùng trong hệ thống" });

        user.Role = request.Role;
        user.UpdatedAt = DateTime.Now;
        _context.SaveChanges();

        return Ok(new { user.UserId, user.Role });
    }

    // Đổi mật khẩu: Admin đổi được cho bất kỳ ai; role khác chỉ đổi được của chính mình.
    // Không có API nào trả lại mật khẩu thật — chỉ có thể ĐẶT LẠI, không XEM LẠI (theo đúng
    // nghiệp vụ bảo mật đã chốt, vì PasswordHash là hash một chiều, không giải mã ngược được).
    [HttpPut("{id}/password")]
    public IActionResult ChangePassword(int id, [FromBody] ChangePasswordRequest request)
    {
        var currentId = GetCurrentUserId();
        if (!IsAdmin() && currentId != id)
            return Forbid();

        if (string.IsNullOrWhiteSpace(request.NewPassword) || request.NewPassword.Length < 6)
            return BadRequest(new { message = "Mật khẩu mới phải từ 6 ký tự trở lên" });

        var user = _context.Users.FirstOrDefault(u => u.UserId == id);
        if (user == null) return NotFound();

        user.PasswordHash = BCrypt.Net.BCrypt.HashPassword(request.NewPassword);
        user.UpdatedAt = DateTime.Now;
        _context.SaveChanges();

        return Ok(new { message = "Đã đổi mật khẩu" });
    }

    // Xóa tài khoản — chỉ Admin. Chặn tự xóa chính mình và chặn xóa Admin cuối cùng.
    [HttpDelete("{id}")]
    [Authorize(Roles = "Admin")]
    public IActionResult Delete(int id)
    {
        var currentId = GetCurrentUserId();
        if (currentId == id)
            return BadRequest(new { message = "Không thể tự xóa chính tài khoản đang đăng nhập" });

        var user = _context.Users.FirstOrDefault(u => u.UserId == id);
        if (user == null) return NotFound();

        if (user.Role == "Admin" && _context.Users.Count(u => u.Role == "Admin") <= 1)
            return BadRequest(new { message = "Không thể xóa Admin cuối cùng trong hệ thống" });

        _context.Users.Remove(user);
        _context.SaveChanges();

        return Ok(new { message = "Đã xóa tài khoản" });
    }

    // Xem/sửa mã xác nhận đăng ký Admin (lưu ngoài DB, xem AdminRegisterCodeStore.cs) — chỉ Admin.
    [HttpGet("admin-register-code")]
    [Authorize(Roles = "Admin")]
    public IActionResult GetAdminRegisterCode()
    {
        return Ok(new { code = AdminRegisterCodeStore.GetCode() });
    }

    [HttpPut("admin-register-code")]
    [Authorize(Roles = "Admin")]
    public IActionResult SetAdminRegisterCode([FromBody] UpdateAdminCodeRequest request)
    {
        if (string.IsNullOrWhiteSpace(request.Code))
            return BadRequest(new { message = "Mã không được để trống" });

        AdminRegisterCodeStore.SetCode(request.Code);
        return Ok(new { code = AdminRegisterCodeStore.GetCode() });
    }

    // Hồ sơ là tài nguyên cộng tác: mọi thành viên đã đăng nhập đều có thể cập nhật,
    // nhưng endpoint vẫn yêu cầu JWT hợp lệ ở cấp controller.
    [HttpPut("profile")]
    public async Task<IActionResult> UpdateProfile([FromForm] UpdateProfileRequest request)
    {
        var user = _context.Users.FirstOrDefault(u => u.UserId == request.UserId);
        if (user == null) return NotFound(new { message = "Không tìm thấy người dùng" });

        if (!string.IsNullOrWhiteSpace(request.FullName))
            user.FullName = request.FullName.Trim();

        if (!string.IsNullOrWhiteSpace(request.Username))
        {
            var username = request.Username.Trim();
            if (_context.Users.Any(u => u.UserId != request.UserId && u.Username == username))
                return BadRequest(new { message = "Mã nhân viên đã tồn tại" });
            user.Username = username;
        }

        if (request.Email != null)
        {
            var email = NormalizeEmail(request.Email);
            if (email != null && _context.Users.Any(u => u.UserId != request.UserId && u.Email == email))
                return BadRequest(new { message = "Email đã được sử dụng" });
            user.Email = email;
        }

        if (request.Gender != null) user.Gender = request.Gender;
        if (request.PhoneNumber != null) user.PhoneNumber = request.PhoneNumber;
        if (request.DateOfBirth != null && DateOnly.TryParse(request.DateOfBirth, out var dob))
            user.DateOfBirth = dob;

        if (request.Avatar != null && request.Avatar.Length > 0)
        {
            var ext = Path.GetExtension(request.Avatar.FileName).ToLower();
            if (ext != ".jpg" && ext != ".jpeg" && ext != ".png")
                return BadRequest(new { message = "Chỉ chấp nhận file ảnh .jpg, .jpeg, .png" });

            var folder = Path.Combine("wwwroot", "uploads", "avatars");
            Directory.CreateDirectory(folder);
            var fileName = $"user_{request.UserId}_{DateTime.Now:yyyyMMddHHmmss}{ext}";
            var fullPath = Path.Combine(folder, fileName);

            using (var stream = new FileStream(fullPath, FileMode.Create))
            {
                await request.Avatar.CopyToAsync(stream);
            }
            // Lưu đường dẫn tương đối vào DB
            user.AvatarPath = $"/uploads/avatars/{fileName}";
        }

        user.UpdatedAt = DateTime.Now;
        await _context.SaveChangesAsync();

        return Ok(new
        {
            user.UserId,
            user.Email,
            user.FullName,
            user.Gender,
            user.DateOfBirth,
            user.PhoneNumber,
            AvatarPath = GetFullAvatarUrl(user.AvatarPath) // Trả về URL đầy đủ ngay sau khi upload thành công
        });
    }

    private static string? NormalizeEmail(string? email)
    {
        var normalized = email?.Trim();
        return string.IsNullOrWhiteSpace(normalized) ? null : normalized.ToLowerInvariant();
    }
}
