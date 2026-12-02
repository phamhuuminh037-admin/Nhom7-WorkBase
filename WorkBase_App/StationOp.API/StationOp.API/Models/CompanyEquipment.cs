namespace StationOp.API.Models;

public class CompanyEquipment
{
    public int EquipmentId { get; set; }
    public string EquipmentName { get; set; } = null!;
    public int? CategoryId { get; set; }
    public string? EquipmentCode { get; set; }
    public bool IsConsumable { get; set; }
    public string? Unit { get; set; }
    public string? Note { get; set; }
    public DateTime CreatedAt { get; set; }
    public virtual DeviceCategory? Category { get; set; }
}
