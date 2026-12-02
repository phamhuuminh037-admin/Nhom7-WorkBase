namespace StationOp.API.Models;

public sealed class WorkspaceConfiguration
{
    public string ProductName { get; set; } = "WorkBase";
    public string OrganizationName { get; set; } = string.Empty;
    public string TemplateId { get; set; } = "technical";
    public string IndustryName { get; set; } = "Kỹ thuật, vận hành";
    public string LocationLabel { get; set; } = "Địa điểm";
    public string AssetLabel { get; set; } = "Thiết bị";
    public string PartnerLabel { get; set; } = "Đối tác";
    public string[] TaskSubtypes { get; set; } = [];
    public string[] EnabledModules { get; set; } = [];
    public bool IsConfigured { get; set; }
    public DateTimeOffset? ConfiguredAt { get; set; }
}

public sealed class WorkspaceTemplate
{
    public required string Id { get; init; }
    public required string Name { get; init; }
    public required string Description { get; init; }
    public required string Icon { get; init; }
    public required string LocationLabel { get; init; }
    public required string AssetLabel { get; init; }
    public required string PartnerLabel { get; init; }
    public required string[] TaskSubtypes { get; init; }
    public required string[] EnabledModules { get; init; }
}

public sealed class ConfigureWorkspaceRequest
{
    public string OrganizationName { get; set; } = string.Empty;
    public string TemplateId { get; set; } = string.Empty;
}
