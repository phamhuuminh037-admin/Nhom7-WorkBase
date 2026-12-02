using System;
using System.Collections.Generic;

namespace StationOp.API.Models;

public partial class DeviceCategory
{
    public int CategoryId { get; set; }

    public string CategoryName { get; set; } = null!;

    public virtual ICollection<Device> Devices { get; set; } = new List<Device>();
}
