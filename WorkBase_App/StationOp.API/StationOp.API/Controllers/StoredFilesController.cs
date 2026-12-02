using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using SkiaSharp;
using StationOp.API.Data;
using StationOp.API.Models;
using System.Security.Claims;
using System.IO.Compression;

namespace StationOp.API.Controllers;

[ApiController]
[Route("api/[controller]")]
[Authorize]
public class StoredFilesController : ControllerBase
{
    public sealed class SelectedFilesRequest
    {
        public List<int> Ids { get; set; } = [];
    }

    public sealed class RenameStoredFileRequest
    {
        public string Name { get; set; } = null!;
    }

    private static readonly HashSet<string> DocumentTypes = new(StringComparer.OrdinalIgnoreCase)
    {
        "application/pdf",
        "application/msword",
        "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
        "application/vnd.ms-excel",
        "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
        "text/plain"
    };
    private readonly StationOpDbContext _context;
    private readonly IWebHostEnvironment _environment;

    public StoredFilesController(StationOpDbContext context, IWebHostEnvironment environment)
    {
        _context = context;
        _environment = environment;
    }

    [HttpGet]
    public async Task<IActionResult> Search([FromQuery] string? q, [FromQuery] string? entityType, [FromQuery] int? entityId)
    {
        var query = _context.StoredFiles.AsNoTracking().AsQueryable();
        if (!string.IsNullOrWhiteSpace(entityType))
            query = query.Where(x => x.EntityType == entityType);
        if (entityId.HasValue)
            query = query.Where(x => x.EntityId == entityId);
        if (!string.IsNullOrWhiteSpace(q))
        {
            query = query.Where(x =>
                x.OriginalName.Contains(q) ||
                (x.Note != null && x.Note.Contains(q)) ||
                (x.EntityType == "task" && _context.BacklogTasks.Any(t =>
                    t.TaskId == x.EntityId && (t.Reason.Contains(q) ||
                    (t.Location != null && t.Location.Contains(q))))) ||
                (x.EntityType == "partner" && _context.Carriers.Any(c =>
                    c.CarrierId == x.EntityId && c.CarrierName.Contains(q))));
        }

        var files = await query.OrderByDescending(x => x.CreatedAt)
            .Take(300)
            .Select(x => new
            {
                x.StoredFileId, x.OriginalName, x.ContentType, x.Size, x.Category,
                x.EntityType, x.EntityId, x.Note, x.UploadedByUserId, x.CreatedAt,
                entityLabel = x.EntityType == "task"
                    ? _context.BacklogTasks.Where(t => t.TaskId == x.EntityId)
                        .Select(t => t.Reason).FirstOrDefault()
                    : x.EntityType == "partner"
                        ? _context.Carriers.Where(c => c.CarrierId == x.EntityId)
                            .Select(c => c.CarrierName).FirstOrDefault()
                        : null,
                downloadUrl = $"/api/StoredFiles/{x.StoredFileId}/download"
            })
            .ToListAsync();
        return Ok(files);
    }

    [HttpPost]
    [RequestSizeLimit(25 * 1024 * 1024)]
    public async Task<IActionResult> Upload([FromForm] IFormFile file, [FromForm] string entityType,
        [FromForm] int entityId, [FromForm] string? note)
    {
        if (file.Length == 0 || file.Length > 20 * 1024 * 1024)
            return BadRequest(new { message = "Tệp trống hoặc vượt quá 20 MB" });
        if (entityType != "partner" && entityType != "task")
            return BadRequest(new { message = "Loại liên kết tệp không hợp lệ" });

        var extension = Path.GetExtension(file.FileName).ToLowerInvariant();
        var isImage = file.ContentType.StartsWith("image/", StringComparison.OrdinalIgnoreCase) ||
            extension is ".jpg" or ".jpeg" or ".png" or ".webp" or ".heic" or ".heif";
        var documentExtensions = new HashSet<string>(StringComparer.OrdinalIgnoreCase)
        {
            ".pdf", ".doc", ".docx", ".xls", ".xlsx", ".txt"
        };
        if (!isImage && !documentExtensions.Contains(extension) &&
            !DocumentTypes.Contains(file.ContentType))
            return BadRequest(new { message = "Chỉ hỗ trợ ảnh, PDF, Word, Excel hoặc TXT" });
        var storedContentType = isImage
            ? "image/jpeg"
            : ResolveContentType(extension, file.ContentType);

        var folder = Path.Combine(_environment.WebRootPath, "uploads", "stored", DateTime.Now.Year.ToString(), DateTime.Now.Month.ToString());
        Directory.CreateDirectory(folder);
        var category = isImage ? "image" : "document";
        var name = isImage
            ? $"{entityType}_{entityId}_{Guid.NewGuid():N}.jpg"
            : $"{entityType}_{entityId}_{Guid.NewGuid():N}{extension}";
        var fullPath = Path.Combine(folder, name);

        if (isImage)
        {
            await using var input = file.OpenReadStream();
            using var image = SKBitmap.Decode(input);
            if (image == null || image.Width == 0 || image.Height == 0)
                return BadRequest(new { message = "Không thể đọc nội dung ảnh" });

            var scale = Math.Min(1d, 1600d / Math.Max(image.Width, image.Height));
            var targetWidth = Math.Max(1, (int)Math.Round(image.Width * scale));
            var targetHeight = Math.Max(1, (int)Math.Round(image.Height * scale));
            using var resized = image.Width == targetWidth && image.Height == targetHeight
                ? image.Copy()
                : image.Resize(new SKImageInfo(targetWidth, targetHeight), SKSamplingOptions.Default);
            if (resized == null)
                return BadRequest(new { message = "Không thể xử lý ảnh" });

            using var encoded = resized.Encode(SKEncodedImageFormat.Jpeg, 68);
            if (encoded == null)
                return BadRequest(new { message = "Không thể nén ảnh" });
            await using var output = System.IO.File.Create(fullPath);
            encoded.SaveTo(output);
        }
        else
        {
            await using var stream = System.IO.File.Create(fullPath);
            await file.CopyToAsync(stream);
        }

        var info = new FileInfo(fullPath);
        var stored = new StoredFile
        {
            OriginalName = await CreateDisplayName(entityType, entityId, extension, isImage),
            ContentType = storedContentType,
            RelativePath = Path.GetRelativePath(_environment.WebRootPath, fullPath).Replace('\\', '/'),
            Size = info.Length,
            Category = category,
            EntityType = entityType,
            EntityId = entityId,
            Note = note?.Trim(),
            UploadedByUserId = CurrentUserId()
        };
        _context.StoredFiles.Add(stored);
        await _context.SaveChangesAsync();
        return Ok(new
        {
            stored.StoredFileId, stored.OriginalName, stored.ContentType, stored.Size,
            stored.Category, stored.EntityType, stored.EntityId, stored.Note,
            stored.CreatedAt, downloadUrl = $"/api/StoredFiles/{stored.StoredFileId}/download"
        });
    }

    [HttpGet("{id}/download")]
    public async Task<IActionResult> Download(int id)
    {
        var stored = await _context.StoredFiles.FirstOrDefaultAsync(x => x.StoredFileId == id);
        if (stored == null) return NotFound();
        var path = Path.Combine(_environment.WebRootPath, stored.RelativePath.Replace('/', Path.DirectorySeparatorChar));
        if (!System.IO.File.Exists(path)) return NotFound(new { message = "Tệp lưu trữ không còn tồn tại" });
        return PhysicalFile(path, stored.ContentType, stored.OriginalName);
    }

    [HttpPost("download-selected")]
    public async Task<IActionResult> DownloadSelected(SelectedFilesRequest request)
    {
        var ids = request.Ids.Distinct().Where(id => id > 0).ToList();
        if (ids.Count == 0) return BadRequest(new { message = "Chưa chọn tệp để tải" });
        var files = await _context.StoredFiles
            .Where(file => ids.Contains(file.StoredFileId))
            .ToListAsync();
        if (files.Count == 0) return NotFound(new { message = "Không tìm thấy tệp đã chọn" });

        using var stream = new MemoryStream();
        using (var archive = new ZipArchive(stream, ZipArchiveMode.Create, true))
        {
            foreach (var stored in files)
            {
                var path = Path.Combine(
                    _environment.WebRootPath,
                    stored.RelativePath.Replace('/', Path.DirectorySeparatorChar));
                if (!System.IO.File.Exists(path)) continue;
                var entryName = stored.OriginalName;
                var existingNames = archive.Entries.Select(entry => entry.FullName).ToHashSet(
                    StringComparer.OrdinalIgnoreCase);
                var counter = 2;
                while (existingNames.Contains(entryName))
                {
                    entryName =
                        $"{Path.GetFileNameWithoutExtension(stored.OriginalName)}-{counter}" +
                        Path.GetExtension(stored.OriginalName);
                    counter++;
                }
                var entry = archive.CreateEntry(entryName, CompressionLevel.Optimal);
                await using var entryStream = entry.Open();
                await using var fileStream = System.IO.File.OpenRead(path);
                await fileStream.CopyToAsync(entryStream);
            }
        }
        return File(
            stream.ToArray(),
            "application/zip",
            $"WorkBase-Luu-tru-{DateTime.Now:yyyyMMdd-HHmmss}.zip");
    }

    [HttpDelete("{id}")]
    public async Task<IActionResult> Delete(int id)
    {
        var stored = await _context.StoredFiles.FirstOrDefaultAsync(x => x.StoredFileId == id);
        if (stored == null) return NotFound();
        var path = Path.Combine(_environment.WebRootPath, stored.RelativePath.Replace('/', Path.DirectorySeparatorChar));
        if (System.IO.File.Exists(path)) System.IO.File.Delete(path);
        _context.StoredFiles.Remove(stored);
        await _context.SaveChangesAsync();
        return NoContent();
    }

    [HttpPut("{id}/rename")]
    public async Task<IActionResult> Rename(
        int id, RenameStoredFileRequest request)
    {
        var stored = await _context.StoredFiles.FirstOrDefaultAsync(
            file => file.StoredFileId == id);
        if (stored == null) return NotFound();
        if (string.IsNullOrWhiteSpace(request.Name))
            return BadRequest(new { message = "Tên tệp không được để trống" });

        var extension = Path.GetExtension(stored.OriginalName);
        var name = SanitizeFileName(request.Name.Trim());
        if (string.IsNullOrWhiteSpace(name))
            return BadRequest(new { message = "Tên tệp không hợp lệ" });
        stored.OriginalName = name + extension;
        await _context.SaveChangesAsync();
        return Ok(new { stored.StoredFileId, stored.OriginalName });
    }

    private int? CurrentUserId()
    {
        var claim = User.FindFirst(ClaimTypes.NameIdentifier)?.Value;
        return int.TryParse(claim, out var id) ? id : null;
    }

    private async Task<string> CreateDisplayName(
        string entityType, int entityId, string extension, bool isImage)
    {
        var label = entityType == "task"
            ? await _context.BacklogTasks.Where(t => t.TaskId == entityId)
                .Select(t => t.Reason).FirstOrDefaultAsync()
            : await _context.Carriers.Where(c => c.CarrierId == entityId)
                .Select(c => c.CarrierName).FirstOrDefaultAsync();
        label = string.IsNullOrWhiteSpace(label)
            ? entityType == "task" ? "Nhiem-vu" : "Doi-tac"
            : SanitizeFileName(label);
        var timestamp = DateTime.Now.ToString("yyyyMMdd_HHmmss");
        var finalExtension = isImage ? ".jpg" : extension;
        return $"{label}_{timestamp}{finalExtension}";
    }

    private static string SanitizeFileName(string value)
    {
        var normalized = value.Normalize(System.Text.NormalizationForm.FormD);
        var letters = normalized
            .Where(c => System.Globalization.CharUnicodeInfo.GetUnicodeCategory(c) !=
                System.Globalization.UnicodeCategory.NonSpacingMark)
            .Select(c => char.IsLetterOrDigit(c) ? c : '-');
        var result = string.Concat(letters).Trim('-');
        while (result.Contains("--", StringComparison.Ordinal))
            result = result.Replace("--", "-", StringComparison.Ordinal);
        return result.Length > 80 ? result[..80] : result;
    }

    private static string ResolveContentType(string extension, string supplied) =>
        extension switch
        {
            ".pdf" => "application/pdf",
            ".doc" => "application/msword",
            ".docx" => "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
            ".xls" => "application/vnd.ms-excel",
            ".xlsx" => "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
            ".txt" => "text/plain",
            _ => string.IsNullOrWhiteSpace(supplied)
                ? "application/octet-stream"
                : supplied
        };
}
