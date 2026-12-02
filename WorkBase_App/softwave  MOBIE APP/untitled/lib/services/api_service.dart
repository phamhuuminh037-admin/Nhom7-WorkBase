import 'dart:convert';
import 'dart:typed_data';
import 'http_client.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import '../models/station.dart';
import '../models/device.dart';
import 'session_service.dart';

class ApiService {
  static String get hostUrl {
    if (kIsWeb) {
      // 🟢 Nếu chạy Web: Tự động lấy scheme + host + port mà trình duyệt đang mở
      // Ví dụ: Đang vào http://100.126.4.86:5269 thì nó tự lấy đúng http://100.126.4.86:5269
      return Uri.base.origin;
    }
    // Native app kết nối HTTPS cùng một origin với Flutter Web.
    return 'https://admin-pc.soay-kitchen.ts.net:7290';
  }

  static String get baseUrl => '$hostUrl/api';
  // Helper hỗ trợ ghép URL ảnh đại diện cho UI
  static String? getFullAvatarUrl(String? avatarPath) {
    if (avatarPath == null || avatarPath.isEmpty) return null;
    if (avatarPath.startsWith('http')) return avatarPath;
    final cleanPath = avatarPath.startsWith('/') ? avatarPath : '/$avatarPath';
    return '$hostUrl$cleanPath';
  }

  static http.Client _getHttpClient() => createHttpClient();

  // 🟢 Gắn Bearer Token (nếu đã đăng nhập) vào header của mọi request cần xác thực
  static Future<Map<String, String>> _authHeaders({
    Map<String, String>? extra,
  }) async {
    final token = await SessionService.getToken();
    return {if (token != null) "Authorization": "Bearer $token", ...?extra};
  }

  // ĐĂNG NHẬP — không cần token (đây là API cấp token)
  static Future<Map<String, dynamic>?> login(
    String username,
    String password,
  ) async {
    try {
      final client = _getHttpClient();
      final response = await client.post(
        Uri.parse('$baseUrl/Auth/login'),
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({"username": username, "password": password}),
      );
      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
      return null;
    } catch (e) {
      throw Exception('Lỗi kết nối API: $e');
    }
  }

  static Future<void> requestPasswordReset(String email) async {
    final response = await _getHttpClient().post(
      Uri.parse('$baseUrl/Auth/forgot-password'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'email': email}),
    );
    if (response.statusCode != 200) {
      throw Exception('Không thể gửi yêu cầu khôi phục mật khẩu');
    }
  }

  static Future<void> resetPassword(String token, String newPassword) async {
    final response = await _getHttpClient().post(
      Uri.parse('$baseUrl/Auth/reset-password'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'token': token, 'newPassword': newPassword}),
    );
    if (response.statusCode != 200) {
      final body = response.body.isEmpty ? null : jsonDecode(response.body);
      throw Exception(
        body?['message'] ?? 'Liên kết đặt lại mật khẩu không hợp lệ',
      );
    }
  }

  static Future<Map<String, dynamic>> getWorkspaceConfiguration() async {
    final response = await _getHttpClient().get(
      Uri.parse('$baseUrl/WorkspaceConfiguration'),
    );
    if (response.statusCode != 200) {
      throw Exception('Không thể tải cấu hình không gian làm việc');
    }
    return (jsonDecode(response.body) as Map).cast<String, dynamic>();
  }

  static Future<List<Map<String, dynamic>>> getWorkspaceTemplates() async {
    final response = await _getHttpClient().get(
      Uri.parse('$baseUrl/WorkspaceConfiguration/templates'),
    );
    if (response.statusCode != 200) {
      throw Exception('Không thể tải thư viện mẫu tổ chức');
    }
    return (jsonDecode(response.body) as List).cast<Map<String, dynamic>>();
  }

  static Future<Map<String, dynamic>> configureWorkspace({
    required String organizationName,
    required String templateId,
  }) async {
    final response = await _getHttpClient().post(
      Uri.parse('$baseUrl/WorkspaceConfiguration'),
      headers: await _authHeaders(extra: {'Content-Type': 'application/json'}),
      body: jsonEncode({
        'organizationName': organizationName,
        'templateId': templateId,
      }),
    );
    final data = response.body.isEmpty
        ? <String, dynamic>{}
        : (jsonDecode(response.body) as Map).cast<String, dynamic>();
    if (response.statusCode != 200) {
      throw Exception(data['message'] ?? 'Không thể lưu cấu hình không gian');
    }
    return data;
  }

  // DANH SÁCH TRẠM
  static Future<List<Station>> getStations() async {
    try {
      final client = _getHttpClient();
      final response = await client.get(
        Uri.parse('$baseUrl/Stations'),
        headers: await _authHeaders(),
      );
      if (response.statusCode == 200) {
        List<dynamic> body = jsonDecode(response.body);
        return body.map((item) => Station.fromJson(item)).toList();
      }

      if (response.statusCode == 401) {
        throw Exception('Phiên đăng nhập đã hết hạn, vui lòng đăng nhập lại');
      }
      throw Exception('Mã lỗi máy chủ: ${response.statusCode}');
    } catch (e) {
      throw Exception('Lỗi kết nối API: $e');
    }
  }

  static Future<void> saveStation({
    int? stationId,
    required String stationCode,
    required String stationName,
    String? wardCode,
    String? wardName,
    String? address,
    String? gpsCoordinates,
  }) async {
    final body = jsonEncode({
      'stationCode': stationCode,
      'stationName': stationName,
      'wardCode': wardCode,
      'wardName': wardName,
      'address': address,
      'gpsCoordinates': gpsCoordinates,
    });
    final headers = await _authHeaders(
      extra: {'Content-Type': 'application/json'},
    );
    final response = stationId == null
        ? await _getHttpClient().post(
            Uri.parse('$baseUrl/Stations'),
            headers: headers,
            body: body,
          )
        : await _getHttpClient().put(
            Uri.parse('$baseUrl/Stations/$stationId'),
            headers: headers,
            body: body,
          );
    if (response.statusCode != 200) {
      final data = response.body.isEmpty ? null : jsonDecode(response.body);
      throw Exception(data?['message'] ?? 'Không thể lưu trạm');
    }
  }

  static Future<void> deleteStation(int stationId) async {
    final response = await _getHttpClient().delete(
      Uri.parse('$baseUrl/Stations/$stationId'),
      headers: await _authHeaders(),
    );
    if (response.statusCode != 200) {
      final data = response.body.isEmpty ? null : jsonDecode(response.body);
      throw Exception(data?['message'] ?? 'Không thể xóa trạm');
    }
  }

  // DANH SÁCH THIẾT BỊ CỦA 1 TRẠM
  static Future<List<Device>> getDevicesByStation(int stationId) async {
    final client = _getHttpClient();
    final response = await client.get(
      Uri.parse('$baseUrl/Stations/$stationId/devices'),
      headers: await _authHeaders(),
    );
    if (response.statusCode == 200) {
      List<dynamic> body = jsonDecode(response.body);
      return body.map((e) => Device.fromJson(e)).toList();
    }
    throw Exception('Lỗi tải danh sách thiết bị: ${response.statusCode}');
  }

  // DANH SÁCH ĐỒNG HỒ ĐIỆN CỦA 1 TRẠM (hỗ trợ nhiều đồng hồ/trạm)
  static Future<List<Map<String, dynamic>>> getMeters(int stationId) async {
    final client = _getHttpClient();
    final response = await client.get(
      Uri.parse('$baseUrl/Stations/$stationId/meters'),
      headers: await _authHeaders(),
    );
    if (response.statusCode == 200) {
      List<dynamic> body = jsonDecode(response.body);
      return body.cast<Map<String, dynamic>>();
    }
    return [];
  }

  static Future<List<Map<String, dynamic>>> getDeviceCategories() async {
    final response = await _getHttpClient().get(
      Uri.parse('$baseUrl/DeviceCategories'),
      headers: await _authHeaders(),
    );
    if (response.statusCode != 200) {
      throw Exception('Không thể tải loại thiết bị');
    }
    return (jsonDecode(response.body) as List).cast<Map<String, dynamic>>();
  }

  static Future<Map<String, dynamic>> createDeviceCategory(
    String categoryName,
  ) async {
    final response = await _getHttpClient().post(
      Uri.parse('$baseUrl/DeviceCategories'),
      headers: await _authHeaders(extra: {'Content-Type': 'application/json'}),
      body: jsonEncode({'categoryName': categoryName}),
    );
    if (response.statusCode != 200) {
      final body = response.body.isEmpty ? null : jsonDecode(response.body);
      throw Exception(body?['message'] ?? 'Không thể thêm loại thiết bị');
    }
    return (jsonDecode(response.body) as Map).cast<String, dynamic>();
  }

  static Future<List<Map<String, dynamic>>> getCompanyEquipment({
    String? query,
  }) async {
    final uri = Uri.parse('$baseUrl/CompanyEquipment').replace(
      queryParameters: query == null || query.trim().isEmpty
          ? null
          : {'q': query.trim()},
    );
    final response = await _getHttpClient().get(
      uri,
      headers: await _authHeaders(),
    );
    if (response.statusCode != 200) {
      throw Exception('Không thể tải thư viện thiết bị');
    }
    return (jsonDecode(response.body) as List).cast<Map<String, dynamic>>();
  }

  static Future<void> saveCompanyEquipment({
    int? equipmentId,
    required String equipmentName,
    int? categoryId,
    String? equipmentCode,
    bool isConsumable = false,
    String? unit,
    String? note,
  }) async {
    final body = jsonEncode({
      'equipmentName': equipmentName,
      'categoryId': categoryId,
      'equipmentCode': equipmentCode,
      'isConsumable': isConsumable,
      'unit': unit,
      'note': note,
    });
    final headers = await _authHeaders(
      extra: {'Content-Type': 'application/json'},
    );
    final response = equipmentId == null
        ? await _getHttpClient().post(
            Uri.parse('$baseUrl/CompanyEquipment'),
            headers: headers,
            body: body,
          )
        : await _getHttpClient().put(
            Uri.parse('$baseUrl/CompanyEquipment/$equipmentId'),
            headers: headers,
            body: body,
          );
    if (response.statusCode != 200) {
      final data = response.body.isEmpty ? null : jsonDecode(response.body);
      throw Exception(data?['message'] ?? 'Không thể lưu thiết bị công ty');
    }
  }

  static Future<void> createDevice({
    required int stationId,
    required String deviceName,
    required int categoryId,
    String? serialNumber,
    int? maxIndex,
    int? carrierId,
    String? carrierStationCode,
    int? sourceEquipmentId,
  }) async {
    final response = await _getHttpClient().post(
      Uri.parse('$baseUrl/Devices'),
      headers: await _authHeaders(extra: {'Content-Type': 'application/json'}),
      body: jsonEncode({
        'stationId': stationId,
        'deviceName': deviceName,
        'categoryId': categoryId,
        'serialNumber': serialNumber,
        'maxIndex': maxIndex,
        'carrierId': carrierId,
        'carrierStationCode': carrierStationCode,
        'sourceEquipmentId': sourceEquipmentId,
        'status': 'Hoạt động tốt',
      }),
    );
    if (response.statusCode != 200) {
      final body = response.body.isEmpty ? null : jsonDecode(response.body);
      throw Exception(body?['message'] ?? 'Không thể thêm thiết bị');
    }
  }

  // CHỈ SỐ ĐIỆN KỲ TRƯỚC (theo đúng đồng hồ cụ thể)
  static Future<Map<String, dynamic>> getLatestReport(
    int stationId,
    int deviceId,
  ) async {
    final client = _getHttpClient();
    final response = await client.get(
      Uri.parse('$baseUrl/PowerReports/latest/$stationId/$deviceId'),
      headers: await _authHeaders(),
    );
    if (response.statusCode == 200) return jsonDecode(response.body);
    return {'oldIndex': 0};
  }

  static Future<bool> submitPowerReport({
    required int stationId,
    required int deviceId,
    required int oldIndex,
    required int newIndex,
    required int taskId,
    required Uint8List imageBytes,
    required String imageFileName,
  }) async {
    final client = _getHttpClient();
    var request = http.MultipartRequest(
      'POST',
      Uri.parse('$baseUrl/PowerReports'),
    );
    request.headers.addAll(await _authHeaders());
    request.fields['stationId'] = stationId.toString();
    request.fields['deviceId'] = deviceId.toString();
    request.fields['oldIndex'] = oldIndex.toString();
    request.fields['newIndex'] = newIndex.toString();
    request.fields['taskId'] = taskId.toString();
    request.files.add(
      http.MultipartFile.fromBytes(
        'image',
        imageBytes,
        filename: imageFileName,
      ),
    );

    final streamedResponse = await client.send(request);
    final response = await http.Response.fromStream(streamedResponse);

    if (response.statusCode == 200) return true;
    try {
      final data = jsonDecode(response.body);
      throw Exception(data['message'] ?? 'Lỗi gửi báo cáo');
    } catch (_) {
      throw Exception('Lỗi máy chủ (mã ${response.statusCode})');
    }
  }

  static Future<bool> updatePowerReport({
    required int reportId,
    required int stationId,
    required int deviceId,
    required int oldIndex,
    required int newIndex,
    required Uint8List imageBytes,
    required String imageFileName,
  }) async {
    final client = _getHttpClient();
    var request = http.MultipartRequest(
      'PUT',
      Uri.parse('$baseUrl/PowerReports/$reportId'),
    );
    request.headers.addAll(await _authHeaders());
    request.fields['stationId'] = stationId.toString();
    request.fields['deviceId'] = deviceId.toString();
    request.fields['oldIndex'] = oldIndex.toString();
    request.fields['newIndex'] = newIndex.toString();
    request.files.add(
      http.MultipartFile.fromBytes(
        'image',
        imageBytes,
        filename: imageFileName,
      ),
    );

    final streamedResponse = await client.send(request);
    final response = await http.Response.fromStream(streamedResponse);

    if (response.statusCode == 200) return true;
    try {
      final data = jsonDecode(response.body);
      throw Exception(data['message'] ?? 'Lỗi cập nhật báo cáo');
    } catch (_) {
      throw Exception('Lỗi máy chủ (mã ${response.statusCode})');
    }
  }

  // GỬI BÁO CÁO BẢO DƯỠNG / SỰ CỐ THIẾT BỊ
  static Future<Map<String, dynamic>> submitMaintenanceLog({
    required int deviceId,
    required String actionType,
    String? note,
    required int createdBy,
    Uint8List? imageBefore,
    Uint8List? imageAfter,
  }) async {
    final client = _getHttpClient();
    var request = http.MultipartRequest(
      'POST',
      Uri.parse('$baseUrl/MaintenanceLogs'),
    );
    request.headers.addAll(await _authHeaders());
    request.fields['deviceId'] = deviceId.toString();
    request.fields['actionType'] = actionType;
    request.fields['createdBy'] = createdBy.toString();
    if (note != null) request.fields['note'] = note;

    if (imageBefore != null) {
      request.files.add(
        http.MultipartFile.fromBytes(
          'imageBefore',
          imageBefore,
          filename: 'before.jpg',
        ),
      );
    }
    if (imageAfter != null) {
      request.files.add(
        http.MultipartFile.fromBytes(
          'imageAfter',
          imageAfter,
          filename: 'after.jpg',
        ),
      );
    }

    final streamedResponse = await client.send(request);
    final response = await http.Response.fromStream(streamedResponse);

    final data = jsonDecode(response.body);
    if (response.statusCode == 200) return data;
    throw Exception(data['message'] ?? 'Lỗi gửi báo cáo bảo dưỡng');
  }

  static Future<List<dynamic>> getStationHistory(int stationId) async {
    final client = _getHttpClient();
    final response = await client.get(
      Uri.parse('$baseUrl/Stations/$stationId/history'),
      headers: await _authHeaders(),
    );
    if (response.statusCode == 200) return jsonDecode(response.body);
    return [];
  }

  // MỚI: chi tiết cảnh báo kỳ chốt điện sắp hết hạn / yêu cầu chụp lại của 1 trạm
  // (dùng cho panel cảnh báo riêng ở màn Chi tiết trạm, song song panel sự cố thiết bị).
  // Mỗi phần tử: {type: 'ending_soon'|'retake_required', deviceId, deviceName, message}
  static Future<List<Map<String, dynamic>>> getBillingAlerts(
    int stationId,
  ) async {
    final client = _getHttpClient();
    final response = await client.get(
      Uri.parse('$baseUrl/Stations/$stationId/billing-alerts'),
      headers: await _authHeaders(),
    );
    if (response.statusCode == 200) {
      List<dynamic> body = jsonDecode(response.body);
      return body.cast<Map<String, dynamic>>();
    }
    return [];
  }

  static Future<Map<String, dynamic>?> getUserProfile(int userId) async {
    final client = _getHttpClient();
    final response = await client.get(
      Uri.parse('$baseUrl/Users/$userId'),
      headers: await _authHeaders(),
    );
    if (response.statusCode == 200) return jsonDecode(response.body);
    return null;
  }

  static Future<bool> updateProfile({
    required int userId,
    String? fullName,
    String? username,
    String? email,
    String? gender,
    String? dateOfBirth,
    String? phoneNumber,
    Uint8List? avatarBytes,
  }) async {
    final client = _getHttpClient();
    var request = http.MultipartRequest(
      'PUT',
      Uri.parse('$baseUrl/Users/profile'),
    );
    request.headers.addAll(await _authHeaders());
    request.fields['userId'] = userId.toString();
    if (fullName != null) request.fields['fullName'] = fullName;
    if (username != null) request.fields['username'] = username;
    if (email != null) request.fields['email'] = email;
    if (gender != null) request.fields['gender'] = gender;
    if (dateOfBirth != null) request.fields['dateOfBirth'] = dateOfBirth;
    if (phoneNumber != null) request.fields['phoneNumber'] = phoneNumber;
    if (avatarBytes != null) {
      request.files.add(
        http.MultipartFile.fromBytes(
          'avatar',
          avatarBytes,
          filename: 'avatar.jpg',
        ),
      );
    }
    final streamedResponse = await client.send(request);
    final response = await http.Response.fromStream(streamedResponse);
    return response.statusCode == 200;
  }

  static Future<List<Map<String, dynamic>>> getUsers() async {
    final response = await _getHttpClient().get(
      Uri.parse('$baseUrl/Users'),
      headers: await _authHeaders(),
    );
    if (response.statusCode == 200) {
      final body = jsonDecode(response.body) as List<dynamic>;
      return body.cast<Map<String, dynamic>>();
    }
    throw Exception(
      'Không tải được danh sách nhân viên (${response.statusCode})',
    );
  }

  static Future<void> changeUserPassword({
    required int userId,
    required String newPassword,
  }) async {
    final response = await _getHttpClient().put(
      Uri.parse('$baseUrl/Users/$userId/password'),
      headers: await _authHeaders(extra: {'Content-Type': 'application/json'}),
      body: jsonEncode({'newPassword': newPassword}),
    );
    if (response.statusCode != 200) {
      final body = response.body.isEmpty
          ? <String, dynamic>{}
          : (jsonDecode(response.body) as Map).cast<String, dynamic>();
      throw Exception(body['message'] ?? 'Không thể đổi mật khẩu');
    }
  }

  static Future<List<Map<String, dynamic>>> getBacklogTasks() async {
    final response = await _getHttpClient().get(
      Uri.parse('$baseUrl/BacklogTasks'),
      headers: await _authHeaders(),
    );
    if (response.statusCode == 200) {
      return (jsonDecode(response.body) as List<dynamic>)
          .cast<Map<String, dynamic>>();
    }
    throw Exception('Không tải được nhiệm vụ (${response.statusCode})');
  }

  static Future<int> createBacklogTask({
    int? deviceId,
    required String reason,
    String? location,
    String taskType = 'Phát sinh',
    DateTime? dueAt,
    int? carrierId,
    List<int> assignedUserIds = const [],
    String? taskSubtype,
    int? equipmentId,
    String? consumablesNote,
  }) async {
    final response = await _getHttpClient().post(
      Uri.parse('$baseUrl/BacklogTasks'),
      headers: await _authHeaders(extra: {'Content-Type': 'application/json'}),
      body: jsonEncode({
        'deviceId': deviceId,
        'reason': reason,
        'location': location,
        'status': 'Chờ xử lý',
        'taskType': taskType,
        'taskSubtype': taskSubtype,
        'dueAt': dueAt?.toIso8601String(),
        'carrierId': carrierId,
        'assignedUserIds': assignedUserIds,
        'equipmentId': equipmentId,
        'consumablesNote': consumablesNote,
      }),
    );
    if (response.statusCode != 200) {
      final body = response.body.isEmpty ? null : jsonDecode(response.body);
      throw Exception(body?['message'] ?? 'Không thể tạo nhiệm vụ');
    }
    return (jsonDecode(response.body) as Map<String, dynamic>)['taskId'] as int;
  }

  static Future<void> reportBacklogTask({
    required int taskId,
    required String reportNote,
    required bool completed,
    String? consumablesNote,
  }) async {
    final response = await _getHttpClient().put(
      Uri.parse('$baseUrl/BacklogTasks/$taskId'),
      headers: await _authHeaders(extra: {'Content-Type': 'application/json'}),
      body: jsonEncode({
        'status': completed ? 'Hoàn thành' : 'Tồn đọng',
        'reportNote': reportNote,
        'completedAt': completed
            ? DateTime.now().toUtc().toIso8601String()
            : null,
        'consumablesNote': consumablesNote,
      }),
    );
    if (response.statusCode != 200) {
      final body = response.body.isEmpty ? null : jsonDecode(response.body);
      throw Exception(body?['message'] ?? 'Không thể hoàn thành nhiệm vụ');
    }
  }

  static Future<void> updateBacklogTask({
    required int taskId,
    int? deviceId,
    String? reason,
    String? taskType,
    DateTime? dueAt,
    int? carrierId,
    String? location,
    List<int>? assignedUserIds,
    String? taskSubtype,
    int? equipmentId,
    String? consumablesNote,
  }) async {
    final response = await _getHttpClient().put(
      Uri.parse('$baseUrl/BacklogTasks/$taskId'),
      headers: await _authHeaders(extra: {'Content-Type': 'application/json'}),
      body: jsonEncode({
        'deviceId': deviceId,
        'clearDeviceId': deviceId == null,
        'reason': reason,
        'taskType': taskType,
        'taskSubtype': taskSubtype,
        'dueAt': dueAt?.toIso8601String(),
        'clearDueAt': dueAt == null,
        'carrierId': carrierId,
        'clearCarrierId': carrierId == null,
        'location': location,
        'assignedUserIds': assignedUserIds,
        'equipmentId': equipmentId,
        'clearEquipmentId': equipmentId == null,
        'consumablesNote': consumablesNote,
      }),
    );
    if (response.statusCode != 200) {
      final body = response.body.isEmpty ? null : jsonDecode(response.body);
      throw Exception(body?['message'] ?? 'Không thể cập nhật nhiệm vụ');
    }
  }

  static Future<void> acceptBacklogTask(int taskId) async {
    final response = await _getHttpClient().put(
      Uri.parse('$baseUrl/BacklogTasks/$taskId/accept'),
      headers: await _authHeaders(),
    );
    if (response.statusCode != 200) {
      final body = response.body.isEmpty ? null : jsonDecode(response.body);
      throw Exception(body?['message'] ?? 'Không thể nhận nhiệm vụ');
    }
  }

  static Future<List<Map<String, dynamic>>> getCarriers() async {
    final response = await _getHttpClient().get(
      Uri.parse('$baseUrl/Carriers'),
      headers: await _authHeaders(),
    );
    if (response.statusCode == 200) {
      return (jsonDecode(response.body) as List<dynamic>)
          .cast<Map<String, dynamic>>();
    }
    throw Exception(
      'Không tải được thư viện nhà mạng (${response.statusCode})',
    );
  }

  static Future<void> saveCarrier(String name, [int? id]) async {
    final path = id == null ? '$baseUrl/Carriers' : '$baseUrl/Carriers/$id';
    final response = id == null
        ? await _getHttpClient().post(
            Uri.parse(path),
            headers: await _authHeaders(
              extra: {'Content-Type': 'application/json'},
            ),
            body: jsonEncode({'carrierName': name}),
          )
        : await _getHttpClient().put(
            Uri.parse(path),
            headers: await _authHeaders(
              extra: {'Content-Type': 'application/json'},
            ),
            body: jsonEncode({'carrierName': name}),
          );
    if (response.statusCode != 200) {
      final body = response.body.isEmpty ? null : jsonDecode(response.body);
      throw Exception(body?['message'] ?? 'Không thể lưu nhà mạng/đối tác');
    }
  }

  static Future<List<Map<String, dynamic>>> getStoredFiles({
    String? query,
    String? entityType,
    int? entityId,
  }) async {
    final normalizedQuery = query?.trim();
    final params = <String, String>{};
    if (normalizedQuery != null && normalizedQuery.isNotEmpty) {
      params['q'] = normalizedQuery;
    }
    if (entityType != null) params['entityType'] = entityType;
    if (entityId != null) params['entityId'] = '$entityId';
    final uri = Uri.parse(
      '$baseUrl/StoredFiles',
    ).replace(queryParameters: params);
    final response = await _getHttpClient().get(
      uri,
      headers: await _authHeaders(),
    );
    if (response.statusCode == 200) {
      return (jsonDecode(response.body) as List<dynamic>)
          .cast<Map<String, dynamic>>();
    }
    throw Exception('Không tải được kho lưu trữ (${response.statusCode})');
  }

  static Future<void> uploadStoredFile({
    required String entityType,
    required int entityId,
    required String fileName,
    required Uint8List bytes,
    String? note,
  }) async {
    final request = http.MultipartRequest(
      'POST',
      Uri.parse('$baseUrl/StoredFiles'),
    );
    request.headers.addAll(await _authHeaders());
    request.fields['entityType'] = entityType;
    request.fields['entityId'] = '$entityId';
    if (note != null) request.fields['note'] = note;
    request.files.add(
      http.MultipartFile.fromBytes(
        'file',
        bytes,
        filename: fileName,
        contentType: MediaType.parse(_mimeTypeFor(fileName)),
      ),
    );
    final streamed = await _getHttpClient().send(request);
    final response = await http.Response.fromStream(streamed);
    if (response.statusCode != 200) {
      final body = response.body.isEmpty ? null : jsonDecode(response.body);
      throw Exception(body?['message'] ?? 'Không thể lưu tệp');
    }
  }

  static String _mimeTypeFor(String fileName) {
    final extension = fileName.split('.').last.toLowerCase();
    return switch (extension) {
      'jpg' || 'jpeg' => 'image/jpeg',
      'png' => 'image/png',
      'webp' => 'image/webp',
      'pdf' => 'application/pdf',
      'doc' => 'application/msword',
      'docx' =>
        'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
      'xls' => 'application/vnd.ms-excel',
      'xlsx' =>
        'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      'txt' => 'text/plain',
      _ => 'application/octet-stream',
    };
  }

  static Future<void> updateCarrierNote(
    int id,
    String name,
    String note,
  ) async {
    final response = await _getHttpClient().put(
      Uri.parse('$baseUrl/Carriers/$id'),
      headers: await _authHeaders(extra: {'Content-Type': 'application/json'}),
      body: jsonEncode({'carrierName': name, 'note': note}),
    );
    if (response.statusCode != 200) {
      final body = response.body.isEmpty ? null : jsonDecode(response.body);
      throw Exception(body?['message'] ?? 'Không thể lưu ghi chú đối tác');
    }
  }

  static Future<Uri> storedFileDownloadUri(String path) async {
    final token = await SessionService.getToken();
    return Uri.parse(
      '$hostUrl$path',
    ).replace(queryParameters: token == null ? null : {'access_token': token});
  }

  static Future<Uint8List> downloadStoredFile(String path) async {
    final response = await _getHttpClient().get(
      Uri.parse('$hostUrl$path'),
      headers: await _authHeaders(),
    );
    if (response.statusCode != 200) {
      throw Exception('Không thể tải tệp (${response.statusCode})');
    }
    return response.bodyBytes;
  }

  static Future<void> deleteStoredFile(int id) async {
    final response = await _getHttpClient().delete(
      Uri.parse('$baseUrl/StoredFiles/$id'),
      headers: await _authHeaders(),
    );
    if (response.statusCode != 204) {
      final body = response.body.isEmpty ? null : jsonDecode(response.body);
      throw Exception(body?['message'] ?? 'Không thể xóa tệp');
    }
  }

  static Future<void> renameStoredFile(int id, String name) async {
    final response = await _getHttpClient().put(
      Uri.parse('$baseUrl/StoredFiles/$id/rename'),
      headers: await _authHeaders(extra: {'Content-Type': 'application/json'}),
      body: jsonEncode({'name': name}),
    );
    if (response.statusCode != 200) {
      final body = response.body.isEmpty ? null : jsonDecode(response.body);
      throw Exception(body?['message'] ?? 'Không thể đổi tên tệp');
    }
  }

  static Future<Uint8List> downloadSelectedStoredFiles(List<int> ids) async {
    final response = await _getHttpClient().post(
      Uri.parse('$baseUrl/StoredFiles/download-selected'),
      headers: await _authHeaders(extra: {'Content-Type': 'application/json'}),
      body: jsonEncode({'ids': ids}),
    );
    if (response.statusCode != 200) {
      final body = response.body.isEmpty ? null : jsonDecode(response.body);
      throw Exception(body?['message'] ?? 'Không thể tải các tệp đã chọn');
    }
    return response.bodyBytes;
  }

  static Future<void> createUser({
    required String username,
    required String password,
    required String fullName,
    required String email,
    String? gender,
    String? dateOfBirth,
    String? phoneNumber,
  }) async {
    final response = await _getHttpClient().post(
      Uri.parse('$baseUrl/Users'),
      headers: await _authHeaders(extra: {'Content-Type': 'application/json'}),
      body: jsonEncode({
        'username': username,
        'password': password,
        'fullName': fullName,
        'email': email,
        'gender': gender,
        'dateOfBirth': dateOfBirth,
        'phoneNumber': phoneNumber,
        'role': 'Technician',
      }),
    );
    if (response.statusCode != 200) {
      final body = response.body.isNotEmpty ? jsonDecode(response.body) : null;
      throw Exception(body?['message'] ?? 'Không thể thêm nhân viên');
    }
  }
}
