using System.ComponentModel.DataAnnotations;

namespace StationOp.API.Models;

public class StoredFile
{
    public int StoredFileId { get; set; }
    [MaxLength(255)] public string OriginalName { get; set; } = string.Empty;
    [MaxLength(100)] public string ContentType { get; set; } = string.Empty;
    [MaxLength(500)] public string RelativePath { get; set; } = string.Empty;
    public long Size { get; set; }
    [MaxLength(30)] public string Category { get; set; } = "document";
    [MaxLength(30)] public string EntityType { get; set; } = string.Empty;
    public int EntityId { get; set; }
    [MaxLength(500)] public string? Note { get; set; }
    public int? UploadedByUserId { get; set; }
    public DateTime CreatedAt { get; set; } = DateTime.Now;
}
