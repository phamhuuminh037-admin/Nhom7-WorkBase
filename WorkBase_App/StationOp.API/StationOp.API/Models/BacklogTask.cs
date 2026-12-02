using System;
using System.Collections.Generic;

namespace StationOp.API.Models;

public partial class BacklogTask
{
    public int TaskId { get; set; }

    public int? DeviceId { get; set; }

    public string? Location { get; set; }

    public string Reason { get; set; } = null!;

    public string? Status { get; set; }

    public string TaskType { get; set; } = "Phát sinh";

    public string? TaskSubtype { get; set; }

    public int? CreatedByUserId { get; set; }

    public string? AcceptedUserIds { get; set; }

    public DateTime? DueAt { get; set; }

    public int? CarrierId { get; set; }

    public string? AssignedUserIds { get; set; }

    public string? ReportNote { get; set; }

    public int? ReportedByUserId { get; set; }

    public DateTime? CreatedAt { get; set; }

    public DateTime? CompletedAt { get; set; }

    public int? EquipmentId { get; set; }

    public string? ConsumablesNote { get; set; }

    public virtual Device? Device { get; set; }

    public virtual CompanyEquipment? Equipment { get; set; }
}
