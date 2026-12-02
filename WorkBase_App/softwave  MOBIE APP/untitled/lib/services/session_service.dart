import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'web_session_stub.dart' if (dart.library.html) 'web_session_web.dart';

class SessionService {
  static Future<void> prepareForAppStart({
    bool isPasswordResetRoute = false,
  }) async {
    if (isPasswordResetRoute) return;
    if (!kIsWeb || hasBrowserSessionMarker()) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    resetBrowserLoginRoute();
  }

  static Future<void> saveUser(Map<String, dynamic> user) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('userId', user['userId'] ?? user['UserId'] ?? 0);
    await prefs.setString(
      'fullName',
      (user['fullName'] ?? user['FullName'] ?? '').toString(),
    );
    await prefs.setString(
      'role',
      (user['role'] ?? user['Role'] ?? '').toString(),
    );
    final token = user['token'] ?? user['Token'];
    if (token != null) {
      await prefs.setString('token', token.toString());
    }
    if (kIsWeb) markBrowserSessionActive();
  }

  static Future<String?> getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('token');
  }

  static Future<int> getUserId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt('userId') ?? 0;
  }

  static Future<String> getFullName() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('fullName') ?? '';
  }

  static Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    if (kIsWeb) clearBrowserSessionMarker();
  }
}
