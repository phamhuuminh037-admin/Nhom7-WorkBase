using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using Microsoft.IdentityModel.Tokens;
using StationOp.API.Data;
using StationOp.API.Services;
using System;
using System.IdentityModel.Tokens.Jwt;
using System.Linq;
using System.Security.Claims;
using System.Security.Cryptography;
using System.Text;

[ApiController]
[Route("api/[controller]")]
public class AuthController : ControllerBase
{
    private readonly StationOpDbContext _context;
    private readonly IConfiguration _config;
    private readonly IPasswordResetEmailSender _emailSender;
    private readonly ILogger<AuthController> _logger;

    public AuthController(
        StationOpDbContext context,
        IConfiguration config,
        IPasswordResetEmailSender emailSender,
        ILogger<AuthController> logger)
    {
        _context = context;
        _config = config;
        _emailSender = emailSender;
        _logger = logger;
    }

    public class LoginRequest
    {
        public string Username { get; set; } = string.Empty;
        public string Password { get; set; } = string.Empty;
    }

    [AllowAnonymous]
    [HttpPost("login")]
    public IActionResult Login([FromBody] LoginRequest request)
    {
        var user = _context.Users.FirstOrDefault(u => u.Username == request.Username);
        if (user == null)
            return Unauthorized(new { message = "Sai tài khoản hoặc mật khẩu" });

        // Chấp nhận mật khẩu đã hash (BCrypt) hoặc mật khẩu chưa hash (dữ liệu cũ) để không khóa
        // tài khoản đang tồn tại — mật khẩu chưa hash sẽ tự động được hash lại ngay khi đăng nhập
        // thành công lần này (xem đoạn "tự nâng cấp" bên dưới).
        bool isValid;
        bool looksHashed = user.PasswordHash.StartsWith("$2");
        if (looksHashed)
        {
            isValid = BCrypt.Net.BCrypt.Verify(request.Password, user.PasswordHash);
        }
        else
        {
            isValid = user.PasswordHash == request.Password;
            if (isValid)
            {
                // Tự nâng cấp: lần đăng nhập thành công tiếp theo sẽ dùng BCrypt.Verify như bình thường
                user.PasswordHash = BCrypt.Net.BCrypt.HashPassword(request.Password);
                _context.SaveChanges();
            }
        }

        if (!isValid)
            return Unauthorized(new { message = "Sai tài khoản hoặc mật khẩu" });

        var token = GenerateJwtToken(user);
        return Ok(new { token, user.UserId, user.FullName, user.Role });
    }

    public class RegisterRequest
    {
        public string Username { get; set; } = string.Empty;
        public string? Email { get; set; }
        public string Password { get; set; } = string.Empty;
        public string FullName { get; set; } = string.Empty;
        // "Admin" hoặc "Technician". Giá trị khác/rỗng sẽ tự rơi về "Technician".
        public string Role { get; set; } = "Technician";
        // Bắt buộc nếu Role = "Admin".
        public string? AdminCode { get; set; }
    }

    // Đăng ký tài khoản mới ở màn hình đăng nhập. Không yêu cầu đăng nhập trước (AllowAnonymous)
    // vì đây chính là đường để tạo tài khoản Admin ĐẦU TIÊN sau khi DB bị reset sạch.
    [AllowAnonymous]
    [HttpPost("register")]
    public IActionResult Register([FromBody] RegisterRequest request)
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

        var role = request.Role == "Admin" ? "Admin" : "Technician";

        if (role == "Admin")
        {
            var currentAdminCode = AdminRegisterCodeStore.GetCode();
            if (string.IsNullOrEmpty(request.AdminCode) || request.AdminCode != currentAdminCode)
                return BadRequest(new { message = "Mã xác nhận admin không đúng" });
        }

        var user = new StationOp.API.Models.User
        {
            Username = request.Username,
            Email = email,
            PasswordHash = BCrypt.Net.BCrypt.HashPassword(request.Password),
            FullName = request.FullName,
            Role = role,
            CreatedAt = DateTime.Now,
        };
        _context.Users.Add(user);
        _context.SaveChanges();

        var token = GenerateJwtToken(user);
        return Ok(new { token, user.UserId, user.FullName, user.Role });
    }

    public class ForgotPasswordRequest
    {
        public string Email { get; set; } = string.Empty;
    }

    public class ResetPasswordRequest
    {
        public string Token { get; set; } = string.Empty;
        public string NewPassword { get; set; } = string.Empty;
    }

    [AllowAnonymous]
    [HttpPost("forgot-password")]
    public async Task<IActionResult> ForgotPassword(
        [FromBody] ForgotPasswordRequest request,
        CancellationToken cancellationToken)
    {
        const string responseMessage = "Nếu email tồn tại trong hệ thống, liên kết đặt lại mật khẩu đã được gửi.";
        var email = NormalizeEmail(request.Email);
        if (email == null)
            return Ok(new { message = responseMessage });

        var users = await _context.Users
            .Where(u => u.Email == email)
            .Take(2)
            .ToListAsync(cancellationToken);

        if (users.Count != 1)
            return Ok(new { message = responseMessage });

        var token = Base64UrlEncoder.Encode(RandomNumberGenerator.GetBytes(32));
        var user = users[0];
        user.PasswordResetTokenHash = HashResetToken(token);
        user.PasswordResetTokenExpiresAt = DateTime.UtcNow.AddMinutes(30);
        user.UpdatedAt = DateTime.UtcNow;
        await _context.SaveChangesAsync(cancellationToken);

        var publicWebUrl = _config["PublicWebUrl"];
        try
        {
            if (!Uri.TryCreate(publicWebUrl, UriKind.Absolute, out var publicBaseUri))
                throw new InvalidOperationException("PublicWebUrl phải là URL tuyệt đối.");

            var resetUrl = new Uri(
                new Uri(publicBaseUri.ToString().TrimEnd('/') + "/"),
                $"#/reset_password?token={Uri.EscapeDataString(token)}");
            await _emailSender.SendAsync(user.Email!, resetUrl.AbsoluteUri, cancellationToken);
        }
        catch (Exception ex) when (ex is not OperationCanceledException)
        {
            _logger.LogError(ex, "Không thể gửi email đặt lại mật khẩu cho user {UserId}.", user.UserId);
        }

        return Ok(new { message = responseMessage });
    }

    [AllowAnonymous]
    [HttpPost("reset-password")]
    public async Task<IActionResult> ResetPassword(
        [FromBody] ResetPasswordRequest request,
        CancellationToken cancellationToken)
    {
        if (string.IsNullOrWhiteSpace(request.Token))
            return BadRequest(new { message = "Token đặt lại mật khẩu không hợp lệ hoặc đã hết hạn" });

        if (string.IsNullOrWhiteSpace(request.NewPassword) || request.NewPassword.Length < 6)
            return BadRequest(new { message = "Mật khẩu mới phải từ 6 ký tự trở lên" });

        var tokenHash = HashResetToken(request.Token);
        var now = DateTime.UtcNow;
        var user = await _context.Users.FirstOrDefaultAsync(
            u => u.PasswordResetTokenHash == tokenHash &&
                 u.PasswordResetTokenExpiresAt > now,
            cancellationToken);

        if (user == null)
            return BadRequest(new { message = "Token đặt lại mật khẩu không hợp lệ hoặc đã hết hạn" });

        user.PasswordHash = BCrypt.Net.BCrypt.HashPassword(request.NewPassword);
        user.PasswordResetTokenHash = null;
        user.PasswordResetTokenExpiresAt = null;
        user.UpdatedAt = now;

        try
        {
            await _context.SaveChangesAsync(cancellationToken);
        }
        catch (DbUpdateConcurrencyException)
        {
            return BadRequest(new { message = "Token đặt lại mật khẩu không hợp lệ hoặc đã hết hạn" });
        }

        return Ok(new { message = "Đặt lại mật khẩu thành công" });
    }

    private static string? NormalizeEmail(string? email)
    {
        var normalized = email?.Trim();
        return string.IsNullOrWhiteSpace(normalized) ? null : normalized.ToLowerInvariant();
    }

    private static string HashResetToken(string token) =>
        Convert.ToHexString(SHA256.HashData(Encoding.UTF8.GetBytes(token)));

    private string GenerateJwtToken(StationOp.API.Models.User user)
    {
        var jwtSection = _config.GetSection("Jwt");
        var key = new SymmetricSecurityKey(Encoding.UTF8.GetBytes(jwtSection["Key"]!));
        var creds = new SigningCredentials(key, SecurityAlgorithms.HmacSha256);

        var claims = new[]
        {
            new Claim(ClaimTypes.NameIdentifier, user.UserId.ToString()),
            new Claim(ClaimTypes.Name, user.Username),
            new Claim(ClaimTypes.Role, user.Role),
        };

        var token = new JwtSecurityToken(
            issuer: jwtSection["Issuer"],
            audience: jwtSection["Audience"],
            claims: claims,
            expires: DateTime.UtcNow.AddMinutes(double.Parse(jwtSection["ExpiryMinutes"]!)),
            signingCredentials: creds
        );

        return new JwtSecurityTokenHandler().WriteToken(token);
    }
}
