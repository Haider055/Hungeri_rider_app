import 'dart:math';

import '../utils/Commons.dart';
import 'storage_service.dart';

/// Identifies this phone to the backend on login.
class DeviceIdentity {
  DeviceIdentity._();

  /// Random id made once per install (32 hex chars); kept through logout.
  static Future<String> id() async {
    final storage = StorageService.instance;
    final saved = storage.getDeviceId();
    if (saved != null && saved.isNotEmpty) return saved;

    final rnd = Random.secure();
    final made = List.generate(
      16,
      (_) => rnd.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    await storage.setDeviceId(made);
    return made;
  }

  /// "samsung SM-A546E" on Android, the device's name on iOS.
  static Future<String> name() => Commons.getDeviceName();
}
