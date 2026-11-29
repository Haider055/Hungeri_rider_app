import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'app_colors.dart';

/// Coloured top snackbars, so every message in the app looks the same.
class AppSnack {
  AppSnack._();

  /// Something the rider did worked (accepted, picked up, delivered).
  static void success(String title, String message) => _show(
    title,
    message,
    background: const Color(MyColors.success),
    foreground: Colors.white,
    icon: Icons.check_circle_rounded,
  );

  /// Something failed or was refused.
  static void error(String title, String message) => _show(
    title,
    message,
    background: const Color(MyColors.error),
    foreground: Colors.white,
    icon: Icons.error_rounded,
  );

  /// Neutral news, in the brand colour.
  static void info(String title, String message, {VoidCallback? onTap}) =>
      _show(
        title,
        message,
        background: const Color(MyColors.primary),
        foreground: const Color(MyColors.onPrimary),
        icon: Icons.info_rounded,
        onTap: onTap,
      );

  static void _show(
    String title,
    String message, {
    required Color background,
    required Color foreground,
    required IconData icon,
    VoidCallback? onTap,
  }) {
    Get.snackbar(
      title,
      message,
      snackPosition: SnackPosition.TOP,
      backgroundColor: background,
      colorText: foreground,
      icon: Icon(icon, color: foreground),
      shouldIconPulse: false,
      margin: const EdgeInsets.all(12),
      borderRadius: 14,
      duration: const Duration(seconds: 3),
      boxShadows: [
        BoxShadow(
          color: background.withValues(alpha: 0.35),
          blurRadius: 12,
          offset: const Offset(0, 4),
        ),
      ],
      onTap: onTap == null ? null : (_) => onTap(),
    );
  }
}
