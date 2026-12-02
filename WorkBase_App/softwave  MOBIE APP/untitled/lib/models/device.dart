class Device {
  final int id;
  final String name;
  final String status;
  final bool hasPendingTask;
  final int? categoryId;
  final String categoryName;
  final String serialNumber;
  final int? maxIndex;
  final int? carrierId;
  final String carrierName;
  final String carrierStationCode;

  Device({
    required this.id,
    required this.name,
    required this.status,
    required this.hasPendingTask,
    this.categoryId,
    this.categoryName = '',
    this.serialNumber = '',
    this.maxIndex,
    this.carrierId,
    this.carrierName = '',
    this.carrierStationCode = '',
  });

  factory Device.fromJson(Map<String, dynamic> json) {
    return Device(
      id: json['deviceId'] ?? 0,
      name: (json['deviceName'] ?? '').toString(),
      status: (json['status'] ?? '').toString(),
      hasPendingTask: json['hasPendingTask'] ?? false,
      categoryId: json['categoryId'] as int?,
      categoryName: (json['categoryName'] ?? '').toString(),
      serialNumber: (json['serialNumber'] ?? '').toString(),
      maxIndex: json['maxIndex'] as int?,
      carrierId: json['carrierId'] as int?,
      carrierName: (json['carrierName'] ?? '').toString(),
      carrierStationCode: (json['carrierStationCode'] ?? '').toString(),
    );
  }
}
