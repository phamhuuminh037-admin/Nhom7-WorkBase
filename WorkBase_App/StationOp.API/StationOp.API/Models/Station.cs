using System;
using System.Collections.Generic;

namespace StationOp.API.Models;

public partial class Station
{
    public int StationId { get; set; }

    public string? StationCode { get; set; }

    public string? WardCode { get; set; }

    public string? WardName { get; set; }

    public string StationName { get; set; } = null!;

    public string? Address { get; set; }

    public string? GpsCoordinates { get; set; }

    public DateTime? CreatedAt { get; set; }
}
