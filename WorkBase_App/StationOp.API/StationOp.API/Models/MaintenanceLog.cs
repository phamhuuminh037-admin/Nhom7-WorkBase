using System;
using System.Collections.Generic;

namespace StationOp.API.Models;

public partial class MaintenanceLog
{
    public int LogId { get; set; }

    public int DeviceId { get; set; }

    public string? ActionType { get; set; }

    public string? ImagePathBefore { get; set; }

    public string? ImagePathAfter { get; set; }

    public string? Note { get; set; }

    public DateTime? UpdatedAt { get; set; }

    public int? CreatedBy { get; set; }

    public virtual User? CreatedByNavigation { get; set; }

    public virtual Device Device { get; set; } = null!;
}
