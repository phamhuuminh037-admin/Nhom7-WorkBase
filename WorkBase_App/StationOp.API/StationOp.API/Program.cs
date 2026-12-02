using Microsoft.AspNetCore.Authentication.JwtBearer;
using Microsoft.EntityFrameworkCore;
using Microsoft.IdentityModel.Tokens;
using StationOp.API.Data;
using StationOp.API.Services;
using System.Text;
using System.Text.Encodings.Web;
using System.Text.Json.Serialization; // 🟢 Xử lý JSON
using System.Text.Unicode;

var builder = WebApplication.CreateBuilder(args);

if (builder.Environment.IsDevelopment())
{
    builder.Configuration.AddUserSecrets<Program>(optional: true);
}

// Cấu hình Kestrel thủ công
builder.WebHost.ConfigureKestrel(options =>
{
    options.ListenAnyIP(5269); // HTTP — luôn mở, phục vụ App cài đặt (Android/iOS) và Swagger

    var certFileName = builder.Configuration["HttpsCert:FileName"] ?? "admin-pc.soay-kitchen.ts.net.pfx";
    var certPassword = builder.Configuration["HttpsCert:Password"];
    var certPath = Path.Combine(builder.Environment.ContentRootPath, certFileName);

    if (File.Exists(certPath) && !string.IsNullOrWhiteSpace(certPassword))
    {
        options.ListenAnyIP(7290, listenOptions => listenOptions.UseHttps(certPath, certPassword));
        Console.WriteLine($"[OK] Đã nạp chứng chỉ HTTPS: {certFileName} — cổng 7290 sẵn sàng.");
    }
    else
    {
        Console.WriteLine($"[CẢNH BÁO] Không tìm thấy file chứng chỉ '{certFileName}' (hoặc thiếu mật khẩu trong appsettings.json)." +
            " Bỏ qua HTTPS, chỉ chạy HTTP ở cổng 5269. Camera trên trình duyệt di động sẽ không hoạt động cho tới khi khắc phục.");
    }
});

// --- 1. ĐĂNG KÝ CÁC DỊCH VỤ ---
builder.Services.AddControllers()
    .AddJsonOptions(options =>
    {
        // Cho phép gửi/nhận Tiếng Việt UTF-8 không bị lỗi mã hóa
        options.JsonSerializerOptions.Encoder = JavaScriptEncoder.Create(UnicodeRanges.All);
        // Xử lý lỗi 500 do vòng lặp tham chiếu quan hệ Entity Framework
        options.JsonSerializerOptions.ReferenceHandler = ReferenceHandler.IgnoreCycles;
    });

builder.Services.AddEndpointsApiExplorer();
builder.Services.AddSwaggerGen(options =>
{
    options.AddSecurityDefinition("Bearer", new Microsoft.OpenApi.Models.OpenApiSecurityScheme
    {
        Name = "Authorization",
        Type = Microsoft.OpenApi.Models.SecuritySchemeType.Http,
        Scheme = "Bearer",
        BearerFormat = "JWT",
        In = Microsoft.OpenApi.Models.ParameterLocation.Header,
        Description = "Nhập token dạng: Bearer {token}"
    });
    options.AddSecurityRequirement(new Microsoft.OpenApi.Models.OpenApiSecurityRequirement
    {
        {
            new Microsoft.OpenApi.Models.OpenApiSecurityScheme
            {
                Reference = new Microsoft.OpenApi.Models.OpenApiReference { Type = Microsoft.OpenApi.Models.ReferenceType.SecurityScheme, Id = "Bearer" }
            },
            Array.Empty<string>()
        }
    });
});

// Đăng ký DbContext kết nối SQL Server
builder.Services.AddDbContext<StationOpDbContext>(options =>
    options.UseSqlServer(builder.Configuration.GetConnectionString("DefaultConnection")));
builder.Services.AddSingleton<IPasswordResetEmailSender, SmtpPasswordResetEmailSender>();
builder.Services.AddSingleton<WorkspaceConfigurationStore>();

builder.Services.AddCors(options =>
{
    options.AddPolicy("AllowAll", policy =>
    {
        policy.SetIsOriginAllowed(_ => true)
              .AllowAnyMethod()
              .AllowAnyHeader()
              .AllowCredentials();
    });
});

var jwtSection = builder.Configuration.GetSection("Jwt");
var jwtKey = jwtSection["Key"];
if (string.IsNullOrWhiteSpace(jwtKey) || jwtKey.Length < 32)
{
    throw new InvalidOperationException("Thiếu Jwt:Key hoặc khóa JWT ngắn hơn 32 ký tự. Cấu hình bằng User Secrets (Development) hoặc biến môi trường (Production).");
}
builder.Services.AddAuthentication(options =>
{
    options.DefaultAuthenticateScheme = JwtBearerDefaults.AuthenticationScheme;
    options.DefaultChallengeScheme = JwtBearerDefaults.AuthenticationScheme;
})
.AddJwtBearer(options =>
{
    options.Events = new JwtBearerEvents
    {
        OnMessageReceived = context =>
        {
            if (context.Request.Path.StartsWithSegments("/api/StoredFiles") &&
                context.Request.Query.TryGetValue("access_token", out var token))
            {
                context.Token = token;
            }
            return Task.CompletedTask;
        }
    };
    options.TokenValidationParameters = new TokenValidationParameters
    {
        ValidateIssuer = true,
        ValidateAudience = true,
        ValidateLifetime = true,
        ValidateIssuerSigningKey = true,
        ValidIssuer = jwtSection["Issuer"],
        ValidAudience = jwtSection["Audience"],
        IssuerSigningKey = new SymmetricSecurityKey(Encoding.UTF8.GetBytes(jwtKey))
    };
    // Không còn cần OnMessageReceived đọc access_token từ query string —
    // đó là cơ chế riêng cho kết nối SignalR (WebSocket không gửi được Header
    // Authorization theo cách thông thường). REST API bình thường (polling)
    // luôn gửi JWT qua Header "Authorization: Bearer {token}" nên không cần nữa.
});

// --- 2. KHỞI TẠO ỨNG DỤNG ---
var app = builder.Build();

// --- 3. CẤU HÌNH HTTP REQUEST PIPELINE ---
app.UseDefaultFiles();
app.UseStaticFiles(new StaticFileOptions
{
    OnPrepareResponse = context =>
    {
        context.Context.Response.Headers.CacheControl = "no-store, no-cache, must-revalidate";
        context.Context.Response.Headers.Pragma = "no-cache";
        context.Context.Response.Headers.Expires = "0";
    }
});

if (app.Environment.IsDevelopment())
{
    app.UseSwagger();
    app.UseSwaggerUI();
}

app.UseCors("AllowAll");

app.UseRouting();
app.UseAuthentication();
app.UseAuthorization();

app.MapControllers();
app.Map("/{obsoletePath:regex(^admin($|/.*)|station-op-admin($|/.*)$)}", () => Results.NotFound());
app.Map("/flutter_service_worker.js", () => Results.File(
    Path.Combine(app.Environment.WebRootPath, "flutter_service_worker.js"),
    "application/javascript",
    "flutter_service_worker.js"));
app.MapFallback("/api/{**path}", () => Results.NotFound());
app.MapFallbackToFile("index.html");

app.Run();
