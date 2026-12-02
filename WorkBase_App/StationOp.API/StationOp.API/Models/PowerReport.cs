using System;
using System.Collections.Generic;

namespace StationOp.API.Models;

public partial class PowerReport
{
    public int ReportId { get; set; }

    public int StationId { get; set; }

    public int OldIndex { get; set; }

    public int NewIndex { get; set; }

    public string ImagePathMeter { get; set; } = null!;

    public DateTime? ReportDate { get; set; }

    public int CreatedBy { get; set; }

    public int DeviceId { get; set; }

    public int TaskId { get; set; }

    public string ConfirmStatus { get; set; } = "Đã xác nhận";

    public virtual User CreatedByNavigation { get; set; } = null!;

    public virtual Device? Device { get; set; }

    public virtual BacklogTask? Task { get; set; }
}
