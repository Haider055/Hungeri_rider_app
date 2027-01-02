import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../controllers/LoginController.dart';
import '../utils/app_colors.dart';
import '../utils/app_routes.dart';
import '../utils/app_text_styles.dart';

/// A new rider's number and password. Details and documents come next.
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final controller = Get.find<LoginController>();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  @override
  void dispose() {
    _phone.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final ok = await controller.register(
      rawPhone: _phone.text,
      password: _password.text,
      confirmation: _confirm.text,
    );
    if (!ok) return;
    Get.offAllNamed(AppRoutes.dashboard);
    // Once the dashboard is up, because sign-up reads the rider from it.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => Get.toNamed(AppRoutes.signup),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Become a rider')),
    body: Obx(() {
      final error = controller.error.value;
      final loading = controller.isLoading.value;
      return ListView(
        padding: EdgeInsets.all(20.r),
        children: [
          Text(
            'Create your account, then add your details, driving licence and '
            'police character certificate. Hungeri checks them before you can '
            'take deliveries.',
            style: AppText.small,
          ),
          SizedBox(height: 18.h),
          TextField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9+ ]')),
              LengthLimitingTextInputFormatter(16),
            ],
            decoration: const InputDecoration(
              labelText: 'Phone number',
              hintText: '0301 2345678',
            ),
          ),
          SizedBox(height: 12.h),
          TextField(
            controller: _password,
            obscureText: true,
            decoration: const InputDecoration(
              labelText: 'Password, at least 8 characters',
            ),
          ),
          SizedBox(height: 12.h),
          TextField(
            controller: _confirm,
            obscureText: true,
            onSubmitted: (_) => _submit(),
            decoration: const InputDecoration(labelText: 'Password again'),
          ),
          if (error.isNotEmpty) ...[
            SizedBox(height: 12.h),
            Text(
              error,
              style: AppText.small.copyWith(color: const Color(MyColors.error)),
            ),
          ],
          SizedBox(height: 20.h),
          ElevatedButton(
            onPressed: loading ? null : _submit,
            child: Text(loading ? 'Creating account…' : 'Create account'),
          ),
        ],
      );
    }),
  );
}
