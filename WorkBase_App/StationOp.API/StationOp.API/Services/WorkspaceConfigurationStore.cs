using System.Text.Json;
using StationOp.API.Models;

namespace StationOp.API.Services;

public sealed class WorkspaceConfigurationStore
{
    private static readonly JsonSerializerOptions JsonOptions = new(JsonSerializerDefaults.Web)
    {
        WriteIndented = true
    };

    private readonly SemaphoreSlim _gate = new(1, 1);
    private readonly string _path;
    private readonly WorkspaceTemplate[] _templates =
    [
        new()
        {
            Id = "technical",
            Name = "Kỹ thuật & vận hành",
            Description = "Trạm kỹ thuật, bảo trì thiết bị, công việc định kỳ và sự cố.",
            Icon = "engineering",
            LocationLabel = "Địa điểm",
            AssetLabel = "Thiết bị",
            PartnerLabel = "Đối tác",
            TaskSubtypes = ["Chốt chỉ số điện", "Bảo dưỡng / sửa thiết bị", "Xử lý sự cố", "Kiểm tra định kỳ"],
            EnabledModules = ["tasks", "locations", "assets", "partners", "archive", "employees"]
        },
        new()
        {
            Id = "hotel",
            Name = "Chuỗi khách sạn",
            Description = "Kiểm tra phòng, PCCC, thang máy, điện nước và vệ sinh.",
            Icon = "hotel",
            LocationLabel = "Khách sạn / khu vực",
            AssetLabel = "Tài sản khách sạn",
            PartnerLabel = "Nhà cung cấp",
            TaskSubtypes = ["Vệ sinh và housekeeping", "Kiểm tra PCCC", "Bảo trì phòng", "Thang máy", "Điều hòa"],
            EnabledModules = ["tasks", "locations", "assets", "partners", "archive", "employees"]
        },
        new()
        {
            Id = "retail",
            Name = "Chuỗi cửa hàng",
            Description = "Chuỗi bán lẻ, POS, camera, kho, điện lạnh và kiểm tra cửa hàng.",
            Icon = "store",
            LocationLabel = "Chi nhánh / cửa hàng",
            AssetLabel = "Tài sản cửa hàng",
            PartnerLabel = "Đơn vị phục vụ",
            TaskSubtypes = ["Kiểm tra mở cửa", "POS / mạng", "Camera", "Điện lạnh", "Kiểm kê tồn kho"],
            EnabledModules = ["tasks", "locations", "assets", "partners", "archive", "employees"]
        },
        new()
        {
            Id = "factory",
            Name = "Nhà xưởng & nhà máy",
            Description = "Bảo trì dây chuyền, an toàn lao động, kiểm tra máy móc và công trường.",
            Icon = "factory",
            LocationLabel = "Nhà xưởng / khu vực",
            AssetLabel = "Máy móc",
            PartnerLabel = "Nhà thầu",
            TaskSubtypes = ["Bảo trì dự phòng", "Sửa chữa máy", "Kiểm tra an toàn", "Thay vật tư", "Kiểm định"],
            EnabledModules = ["tasks", "locations", "assets", "partners", "archive", "employees"]
        },
        new()
        {
            Id = "farm",
            Name = "Chuỗi trang trại",
            Description = "Chăn nuôi, trồng trọt, máng ăn, môi trường, kho và chăm sóc theo chu kỳ.",
            Icon = "agriculture",
            LocationLabel = "Trang trại / khu",
            AssetLabel = "Thiết bị trang trại",
            PartnerLabel = "Nhà cung cấp",
            TaskSubtypes = ["Kiểm tra chuồng", "Thức ăn / nước", "Nhiệt độ và thông gió", "Tiêm phòng", "Vệ sinh / khử trùng"],
            EnabledModules = ["tasks", "locations", "assets", "partners", "archive", "employees"]
        }
    ];

    public WorkspaceConfigurationStore(IWebHostEnvironment environment)
    {
        var dataDirectory = Path.Combine(environment.ContentRootPath, "App_Data");
        Directory.CreateDirectory(dataDirectory);
        _path = Path.Combine(dataDirectory, "workspace-config.json");
    }

    public IReadOnlyList<WorkspaceTemplate> GetTemplates() => _templates;

    public async Task<WorkspaceConfiguration> GetAsync(CancellationToken cancellationToken = default)
    {
        await _gate.WaitAsync(cancellationToken);
        try
        {
            if (!File.Exists(_path))
            {
                return DefaultConfiguration();
            }

            await using var stream = File.OpenRead(_path);
            return await JsonSerializer.DeserializeAsync<WorkspaceConfiguration>(
                stream,
                JsonOptions,
                cancellationToken) ?? DefaultConfiguration();
        }
        finally
        {
            _gate.Release();
        }
    }

    public async Task<WorkspaceConfiguration> ConfigureAsync(
        ConfigureWorkspaceRequest request,
        CancellationToken cancellationToken = default)
    {
        if (string.IsNullOrWhiteSpace(request.OrganizationName))
        {
            throw new ArgumentException("Tên tổ chức không được để trống.");
        }

        var template = _templates.SingleOrDefault(x => x.Id == request.TemplateId)
            ?? throw new ArgumentException("Mẫu loại hình không hợp lệ.");

        var configuration = new WorkspaceConfiguration
        {
            ProductName = "WorkBase",
            OrganizationName = request.OrganizationName.Trim(),
            TemplateId = template.Id,
            IndustryName = template.Name,
            LocationLabel = template.LocationLabel,
            AssetLabel = template.AssetLabel,
            PartnerLabel = template.PartnerLabel,
            TaskSubtypes = template.TaskSubtypes,
            EnabledModules = template.EnabledModules,
            IsConfigured = true,
            ConfiguredAt = DateTimeOffset.UtcNow
        };

        await _gate.WaitAsync(cancellationToken);
        try
        {
            var temporaryPath = _path + ".tmp";
            await using (var stream = File.Create(temporaryPath))
            {
                await JsonSerializer.SerializeAsync(stream, configuration, JsonOptions, cancellationToken);
            }
            File.Move(temporaryPath, _path, overwrite: true);
            return configuration;
        }
        finally
        {
            _gate.Release();
        }
    }

    private static WorkspaceConfiguration DefaultConfiguration() => new()
    {
        ProductName = "WorkBase",
        OrganizationName = string.Empty,
        TemplateId = "technical",
        IndustryName = "Kỹ thuật, vận hành",
        LocationLabel = "Địa điểm",
        AssetLabel = "Thiết bị",
        PartnerLabel = "Đối tác",
        TaskSubtypes = ["Kiểm tra định kỳ", "Bảo dưỡng / sửa chữa", "Xử lý sự cố"],
        EnabledModules = ["tasks", "locations", "assets", "partners", "archive", "employees"],
        IsConfigured = false
    };
}
