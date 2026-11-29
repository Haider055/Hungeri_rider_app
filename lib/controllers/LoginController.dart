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

  Future<bool> login() async {
    // Keep digits and a leading +, e.g. "0301 2345678" → "03012345678".
    final phone = phoneController.text.trim().replaceAll(
      RegExp(r'[^0-9+]'),
      '',
    );
    final password = passwordController.text.trim();

    if (phone.isEmpty || password.isEmpty) {
      error.value = 'Please enter your phone number and password.';
      return false;
    }
    if (phone.replaceAll('+', '').length < 10) {
      error.value = 'Please enter a valid phone number, e.g. 0301 2345678.';
      return false;
    }

    isLoading.value = true;
    error.value = '';

    try {
      final response = await http
          .post(
            Uri.parse('${AppConstants.baseUrl}${AppConstants.loginPath}'),
            headers: const {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode(<String, String>{
              'phone': phone,
              'phone_country': 'PK',
              'password': password,
              'device_id': await DeviceIdentity.id(),
              'device_name': await DeviceIdentity.name(),
              'device_type': Platform.isAndroid ? "ANDROID" : "IOS",
            }),
          )
          .timeout(const Duration(seconds: 15));

      final Map<String, dynamic> jsonData = jsonDecode(response.body);

      if (response.statusCode == 200) {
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
