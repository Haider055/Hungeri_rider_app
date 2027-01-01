import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import '../models/user_model.dart';
import '../services/device_identity.dart';
import '../services/push_service.dart';
import '../services/session_service.dart';
import '../services/storage_service.dart';
import '../utils/app_constants.dart';

class LoginController extends GetxController {
  final _session = SessionService.instance;
  final _storage = StorageService.instance;
  final TextEditingController phoneController = TextEditingController();
  final TextEditingController passwordController = TextEditingController();

  final RxBool isLoading = false.obs;
  final RxString error = ''.obs;
  final RxBool obscure = true.obs;

  Rx<UserModel?> get user => _session.user;

  @override
  void onClose() {
    phoneController.dispose();
    passwordController.dispose();
    super.onClose();
  }

  /// Keeps digits and a leading +, e.g. "0301 2345678" → "03012345678".
  static String _clean(String phone) =>
      phone.trim().replaceAll(RegExp(r'[^0-9+]'), '');

  Future<bool> login() async {
    final phone = _clean(phoneController.text);
    final password = passwordController.text.trim();

    if (phone.isEmpty || password.isEmpty) {
      error.value = 'Please enter your phone number and password.';
      return false;
    }
    if (!_looksValid(phone)) return false;
    return _authenticate(AppConstants.loginPath, {
      'phone': phone,
      'password': password,
    });
  }

  /// A new rider. The account opens at once, and works after approval.
  Future<bool> register({
    required String rawPhone,
    required String password,
    required String confirmation,
  }) async {
    final phone = _clean(rawPhone);
    if (!_looksValid(phone)) return false;
    // Sign-in trims the password, so spaces at the ends could never match.
    if (password != password.trim()) {
      error.value = 'The password cannot start or end with a space.';
      return false;
    }
    if (password.length < 8) {
      error.value = 'Use at least 8 characters for the password.';
      return false;
    }
    if (password != confirmation) {
      error.value = 'The two passwords are not the same.';
      return false;
    }
    if (await _needsSmsCode()) {
      error.value =
          'Signing up needs an SMS code, which this version of the app cannot '
          'take. Update the app, or contact Hungeri.';
      return false;
    }
    return _authenticate(AppConstants.registerPath, {
      'phone': phone,
      'password': password,
      'password_confirmation': confirmation,
    });
  }

  bool _looksValid(String phone) {
    if (phone.replaceAll('+', '').length >= 10) return true;
    error.value = 'Please enter a valid phone number, e.g. 0301 2345678.';
    return false;
  }

  /// Staff can switch rider SMS codes on. Unknown counts as off: the server
  /// checks again and says so.
  Future<bool> _needsSmsCode() async {
    try {
      final res = await http
          .get(
            Uri.parse(AppConstants.otpStatusUrl),
            headers: const {'Accept': 'application/json'},
          )
          .timeout(const Duration(seconds: 10));
      return (jsonDecode(res.body) as Map)['data']?['rider'] == true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> _authenticate(String path, Map<String, String> fields) async {
    isLoading.value = true;
    error.value = '';

    try {
      final response = await http
          .post(
            Uri.parse('${AppConstants.baseUrl}$path'),
            headers: const {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode(<String, String>{
              ...fields,
              'phone_country': 'PK',
              'device_id': await DeviceIdentity.id(),
              'device_name': await DeviceIdentity.name(),
              'device_type': Platform.isAndroid ? "ANDROID" : "IOS",
            }),
          )
          .timeout(const Duration(seconds: 15));

      final Map<String, dynamic> jsonData = jsonDecode(response.body);

      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = jsonData['data'] as Map<String, dynamic>?;
        if (data == null) {
          error.value = 'Unexpected response. Please try again.';
          return false;
        }

        final token = data['token'] as String?;
        if (token != null && token.isNotEmpty) {
          await _storage.setToken(token);
        }

        // Accept either { user: {...} } or the rider shape { rider: { user: {...} } }.
        final userJson =
            (data['user'] ?? (data['rider'] as Map?)?['user'])
                as Map<String, dynamic>?;
        if (userJson == null) {
          error.value = 'User data missing. Please try again.';
          return false;
        }

        // /rider/auth/login only signs in riders and already refuses blocked
        // accounts; riders awaiting approval may sign in and see a waiting state.
        await _session.saveUser(UserModel.fromJson(userJson));
        // Push is not part of login: register the handset separately.
        PushService.instance.registerDevice();
        return true;
      }

      if (response.statusCode == 403) {
        error.value = 'Your account has been blocked.';
        return false;
      }

      final errors = jsonData['errors'] as Map<String, dynamic>?;
      if (errors != null && errors.isNotEmpty) {
        final firstError = errors.values.first;
        error.value = firstError is List && firstError.isNotEmpty
            ? firstError.first.toString()
            : firstError.toString();
        return false;
      }

      error.value =
          jsonData['message'] as String? ?? 'Invalid phone number or password.';
      return false;
    } on TimeoutException {
      error.value = 'Request timed out. Please try again.';
      return false;
    } catch (e) {
      error.value = 'Something went wrong. Please try again.';
      return false;
    } finally {
      isLoading.value = false;
    }
  }
}
