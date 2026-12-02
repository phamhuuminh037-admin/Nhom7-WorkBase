namespace StationOp.API.Models;

public partial class DevicePartner
{
    public int DevicePartnerId { get; set; }

    public int StationId { get; set; }

    public int CarrierId { get; set; }

    public int DeviceId { get; set; }

    public string CarrierStationCode { get; set; } = null!;

    public string? Note { get; set; }

    public DateTime CreatedAt { get; set; }

    public virtual Station Station { get; set; } = null!;

    public virtual Carrier Carrier { get; set; } = null!;

    public virtual Device Device { get; set; } = null!;
}
