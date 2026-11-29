import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../utils/app_constants.dart';

class StorageService {
  StorageService._();
  static final StorageService instance = StorageService._();

  final _secure = const FlutterSecureStorage();
  late SharedPreferences _prefs;

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
  }

  Future<void> setToken(String t) =>
      _secure.write(key: AppConstants.tokenKey, value: t);
  Future<String?> getToken() => _secure.read(key: AppConstants.tokenKey);
  Future<void> deleteToken() => _secure.delete(key: AppConstants.tokenKey);

  Future<void> setUser(Map<String, dynamic> user) =>
      _secure.write(key: AppConstants.userKey, value: jsonEncode(user));

  Future<Map<String, dynamic>?> getUser() async {
    final raw = await _secure.read(key: AppConstants.userKey);
    if (raw == null) return null;
    return jsonDecode(raw) as Map<String, dynamic>;
  }

  String? getDeviceId() => _prefs.getString(AppConstants.deviceIdKey);
  Future<void> setDeviceId(String id) =>
      _prefs.setString(AppConstants.deviceIdKey, id);

  /// Clears the session but keeps the device id, which identifies the install.
  Future<void> clearAll() async {
    final deviceId = getDeviceId();
    await _secure.deleteAll();
    await _prefs.clear();
    if (deviceId != null) await setDeviceId(deviceId);
  }
}
