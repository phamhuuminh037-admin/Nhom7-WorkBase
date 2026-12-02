import 'package:flutter/foundation.dart';

class Station {
  final int stationId; // Khóa chính số nguyên — dùng để gọi API
  final String id; // StationCode (VD "PSG_001") — chỉ dùng để hiển thị
  final String name;
  final String address;
  final double latitude;
  final double longitude;
  final String status; // 'PENDING' hoặc 'COMPLETED'
  final String wardCode;
  final String wardName;
  final bool hasWarning;
  final bool
  hasBillingAlert; // MỚI: kỳ chốt điện sắp hết hạn / yêu cầu chụp lại

  Station({
    required this.stationId,
    required this.id,
    required this.name,
    required this.address,
    required this.latitude,
    required this.longitude,
    required this.status,
    this.wardCode = '',
    this.wardName = '',
    this.hasWarning = false,
    this.hasBillingAlert = false,
  });

  factory Station.fromJson(Map<String, dynamic> json) {
    if (kDebugMode) {
      print('DEBUG STATION JSON: $json');
    }

    int parseStationId(dynamic val) {
      if (val == null) return 0;
      if (val is int) return val;
      return int.tryParse(val.toString()) ?? 0;
    }

    dynamic statusVal =
        json['status'] ??
        json['Status'] ??
        json['isCompleted'] ??
        json['IsCompleted'] ??
        json['state'] ??
        json['State'];

    bool isDone = false;
    if (statusVal != null) {
      if (statusVal is bool) {
        isDone = statusVal;
      } else if (statusVal is num) {
        isDone = statusVal == 1;
      } else {
        String str = statusVal.toString().toLowerCase().trim();
        isDone =
            str == 'completed' ||
            str == 'hoàn thành' ||
            str == 'true' ||
            str == '1' ||
            str == 'done' ||
            str == 'ok';
      }
    }

    // Toạ độ: API trả gộp 1 chuỗi "gpsCoordinates": "10.xxx,106.xxx"
    double lat = 0.0, lng = 0.0;
    final gps = (json['gpsCoordinates'] ?? json['GpsCoordinates'])?.toString();
    if (gps != null && gps.contains(',')) {
      final parts = gps.split(',');
      lat = double.tryParse(parts[0].trim()) ?? 0.0;
      lng = double.tryParse(parts[1].trim()) ?? 0.0;
    }

    return Station(
      stationId: parseStationId(json['stationId'] ?? json['StationId']),
      id: (json['stationCode'] ?? json['StationCode'] ?? json['id'] ?? '')
          .toString(),
      name: (json['stationName'] ?? json['StationName'] ?? '').toString(),
      address: (json['address'] ?? json['Address'] ?? '').toString(),
      latitude: lat,
      longitude: lng,
      status: isDone ? 'COMPLETED' : 'PENDING',
      hasWarning: json['hasWarning'] ?? json['HasWarning'] ?? false,
      hasBillingAlert:
          json['hasBillingAlert'] ?? json['HasBillingAlert'] ?? false,
      wardCode: (json['wardCode'] ?? json['WardCode'] ?? '').toString(),
      wardName: (json['wardName'] ?? json['WardName'] ?? '').toString(),
    );
  }
}
