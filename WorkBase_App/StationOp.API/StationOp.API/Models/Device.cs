using System;
using System.Collections.Generic;

namespace StationOp.API.Models;

public partial class Device
{
    public int DeviceId { get; set; }

    public string DeviceName { get; set; } = null!;

    public string? Status { get; set; }

    public int StationId { get; set; }

    [System.ComponentModel.DataAnnotations.Schema.ForeignKey("StationId")]
    public virtual Station? Station { get; set; }

    public int? CategoryId { get; set; }

    public string? SerialNumber { get; set; }

    public int? MaxIndex { get; set; }

    public virtual ICollection<BacklogTask> BacklogTasks { get; set; } = new List<BacklogTask>();

    public virtual DeviceCategory? Category { get; set; }

    public virtual ICollection<MaintenanceLog> MaintenanceLogs { get; set; } = new List<MaintenanceLog>();

    public virtual ICollection<PowerReport> PowerReports { get; set; } = new List<PowerReport>();

    public virtual DevicePartner? Partner { get; set; }

    public int? SourceEquipmentId { get; set; }

    public virtual CompanyEquipment? SourceEquipment { get; set; }
}
