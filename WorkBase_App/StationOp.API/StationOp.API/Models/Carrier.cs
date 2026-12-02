using System;
using System.Collections.Generic;

namespace StationOp.API.Models;

public partial class Carrier
{
    public int CarrierId { get; set; }

    public string CarrierName { get; set; } = null!;

    public string? Note { get; set; }

    public virtual ICollection<DevicePartner> DevicePartners { get; set; } = new List<DevicePartner>();
}
