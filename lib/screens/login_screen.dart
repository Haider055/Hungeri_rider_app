import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import '../controllers/LoginController.dart';
import '../utils/app_colors.dart';
import '../widgets/hungeri_logo.dart';
import '../utils/app_routes.dart';

class LoginScreen extends GetView<LoginController> {
  const LoginScreen({super.key});

  static const Color _brand = Color(MyColors.primary);
  static const Color _brandDark = Color(MyColors.primaryDeep);
  static const Color _brandLight = Color(MyColors.primaryLight);
  static const Color _grey100 = Color(MyColors.grey100);
  static const Color _grey300 = Color(MyColors.grey300);
  static const Color _grey500 = Color(MyColors.grey500);
  static const Color _grey600 = Color(MyColors.grey600);
  static const Color _black = Color(MyColors.black);

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: Colors.white,
        body: Column(
          children: [
            // ── Gradient hero header ────────────────────────
            Container(
              width: double.infinity,
              padding: EdgeInsets.fromLTRB(24.w, 0, 24.w, 40.h),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                  colors: [_brandLight, _brand, _brandDark],
                ),
              ),
              child: SafeArea(
                bottom: false,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned(
                      top: -30,
                      right: -30,
                      child: Container(
                        width: 120.w,
                        height: 120.w,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withValues(alpha: 0.08),
                        ),
                      ),
                    ),
                    Positioned(
                      top: 50.h,
                      right: 60.w,
                      child: Container(
                        width: 46.w,
                        height: 46.w,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withValues(alpha: 0.10),
                        ),
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(height: 12.h),
                        Row(
                          children: [
                            HungeriLogo(height: 36.h, onPrimary: true),
                            const Spacer(),
                            Container(
                              padding: EdgeInsets.symmetric(
                                horizontal: 12.w,
                                vertical: 7.h,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(20.r),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.delivery_dining_rounded,
                                    color: const Color(MyColors.onPrimary),
                                    size: 15.sp,
                                  ),
                                  SizedBox(width: 6.w),
                                  Text(
                                    'Rider Portal',
                                    style: TextStyle(
                                      fontSize: 12.sp,
                                      fontWeight: FontWeight.w600,
                                      color: const Color(MyColors.onPrimary),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: 28.h),
                        Text(
                          'Welcome back',
                          style: TextStyle(
                            fontSize: 30.sp,
                            fontWeight: FontWeight.w800,
                            color: const Color(MyColors.onPrimary),
                            letterSpacing: -0.8,
                            height: 1.1,
                          ),
                        ),
                        SizedBox(height: 6.h),
                        Text(
                          'Sign in to start receiving delivery orders',
                          style: TextStyle(
                            fontSize: 13.sp,
                            color: const Color(
                              MyColors.onPrimary,
                            ).withValues(alpha: 0.92),
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            // ── Form card ────────────────────────────────────
            Expanded(
              child: Transform.translate(
                offset: Offset(0, -24.h),
                child: Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.only(
                      topLeft: Radius.circular(28.r),
                      topRight: Radius.circular(28.r),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.06),
                        blurRadius: 20,
                        offset: const Offset(0, -4),
                      ),
                    ],
                  ),
                  child: SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(24.w, 28.h, 24.w, 24.h),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const _FieldLabel('Phone number'),
                        SizedBox(height: 8.h),
                        _InputField(
                          controller: controller.phoneController,
                          hint: '0301 2345678',
                          keyboard: TextInputType.phone,
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(
                              RegExp(r'[0-9+ ]'),
                            ),
                            LengthLimitingTextInputFormatter(16),
                          ],
                          prefix: const Icon(
                            Icons.phone_outlined,
                            color: _grey500,
                            size: 20,
                          ),
                        ),
                        SizedBox(height: 20.h),
                        const _FieldLabel('Password'),
                        SizedBox(height: 8.h),
                        Obx(
                          () => _PasswordField(
                            controller: controller.passwordController,
                            obscure: controller.obscure.value,
                            onToggle: controller.obscure.toggle,
                            onSubmit: () => _submit(context),
                          ),
                        ),
                        SizedBox(height: 24.h),

                        // ── Error banner ──────────────────────
                        Obx(
                          () => controller.error.value.isNotEmpty
                              ? Container(
                                  width: double.infinity,
                                  padding: EdgeInsets.all(14.r),
                                  margin: EdgeInsets.only(bottom: 16.h),
                                  decoration: BoxDecoration(
                                    color: Colors.red.withValues(alpha: 0.06),
                                    borderRadius: BorderRadius.circular(12.r),
                                    border: Border.all(
                                      color: Colors.red.withValues(alpha: 0.2),
                                    ),
                                  ),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Icon(
                                        Icons.error_outline,
                                        color: Colors.red,
                                        size: 18,
                                      ),
                                      SizedBox(width: 10.w),
                                      Expanded(
                                        child: Text(
                                          controller.error.value,
                                          style: TextStyle(
                                            color: Colors.red,
                                            fontSize: 13.sp,
                                            height: 1.4,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                )
                              : const SizedBox.shrink(),
                        ),

                        // ── Sign in button ────────────────────
                        Obx(
                          () => _SignInButton(
                            isLoading: controller.isLoading.value,
                            onTap: () => _submit(context),
                          ),
                        ),
                        SizedBox(height: 28.h),

                        Row(
                          children: [
                            const Expanded(child: Divider(color: _grey300)),
                            Padding(
                              padding: EdgeInsets.symmetric(horizontal: 16.w),
                              child: Text(
                                'Riders only',
                                style: TextStyle(
                                  fontSize: 12.sp,
                                  color: _grey500,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                            const Expanded(child: Divider(color: _grey300)),
                          ],
                        ),
                        SizedBox(height: 20.h),

                        // ── Info card ─────────────────────────
                        Container(
                          padding: EdgeInsets.all(16.r),
                          decoration: BoxDecoration(
                            color: _grey100,
                            borderRadius: BorderRadius.circular(14.r),
                            border: Border.all(color: _grey300),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 36.w,
                                height: 36.w,
                                decoration: BoxDecoration(
                                  color: _brand.withValues(alpha: 0.12),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.info_outline_rounded,
                                  color: Color(MyColors.primaryText),
                                  size: 18,
                                ),
                              ),
                              SizedBox(width: 12.w),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'New rider?',
                                      style: TextStyle(
                                        fontSize: 13.sp,
                                        fontWeight: FontWeight.w600,
                                        color: _black,
                                      ),
                                    ),
                                    SizedBox(height: 4.h),
                                    Text(
                                      'Sign up with your phone number, driving licence and police '
                                      'character certificate. Hungeri checks them before you start.',
                                      style: TextStyle(
                                        fontSize: 12.sp,
                                        color: _grey600,
                                        height: 1.5,
                                      ),
                                    ),
                                    TextButton(
                                      onPressed: () {
                                        // The two screens share one message.
                                        controller.error.value = '';
                                        Get.toNamed(AppRoutes.register);
                                      },
                                      style: TextButton.styleFrom(
                                        padding: EdgeInsets.zero,
                                      ),
                                      child: const Text('Become a rider'),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _submit(BuildContext context) async {
    FocusScope.of(context).unfocus();
    final success = await controller.login();
    if (success) {
      Get.offAllNamed(AppRoutes.dashboard);
    }
  }
}

// ── Field label ───────────────────────────────────────────────────────────────
class _FieldLabel extends StatelessWidget {
  final String text;
  const _FieldLabel(this.text);

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: TextStyle(
      fontSize: 14.sp,
      fontWeight: FontWeight.w600,
      color: const Color(0xFF1A1A1A),
    ),
  );
}

// ── Generic input field ───────────────────────────────────────────────────────
class _InputField extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final TextInputType keyboard;
  final Widget? prefix;
  final List<TextInputFormatter>? inputFormatters;

  const _InputField({
    required this.controller,
    required this.hint,
    required this.keyboard,
    this.prefix,
    this.inputFormatters,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      keyboardType: keyboard,
      inputFormatters: inputFormatters,
      style: TextStyle(fontSize: 15.sp, color: const Color(0xFF1A1A1A)),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(color: const Color(0xFFBDBDBD), fontSize: 15.sp),
        prefixIcon: prefix != null
            ? Padding(
                padding: EdgeInsets.symmetric(horizontal: 14.w),
                child: prefix,
              )
            : null,
        prefixIconConstraints: BoxConstraints(minWidth: 48.w, minHeight: 48.h),
        filled: true,
        fillColor: const Color(0xFFF7F7F8),
        contentPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 16.h),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12.r),
          borderSide: const BorderSide(color: Color(0xFFE0E0E0), width: 1.5),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12.r),
          borderSide: const BorderSide(
            color: Color(MyColors.primary),
            width: 1.5,
          ),
        ),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12.r)),
      ),
    );
  }
}

// ── Password field ────────────────────────────────────────────────────────────
class _PasswordField extends StatelessWidget {
  final TextEditingController controller;
  final bool obscure;
  final VoidCallback onToggle;
  final VoidCallback onSubmit;

  const _PasswordField({
    required this.controller,
    required this.obscure,
    required this.onToggle,
    required this.onSubmit,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      obscureText: obscure,
      onSubmitted: (_) => onSubmit(),
      style: TextStyle(fontSize: 15.sp, color: const Color(0xFF1A1A1A)),
      decoration: InputDecoration(
        hintText: obscure ? '••••••••' : 'Your password',
        hintStyle: TextStyle(color: const Color(0xFFBDBDBD), fontSize: 15.sp),
        prefixIcon: Padding(
          padding: EdgeInsets.symmetric(horizontal: 14.w),
          child: const Icon(
            Icons.lock_outline,
            color: Color(0xFF9E9E9E),
            size: 20,
          ),
        ),
        prefixIconConstraints: BoxConstraints(minWidth: 48.w, minHeight: 48.h),
        filled: true,
        fillColor: const Color(0xFFF7F7F8),
        contentPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 16.h),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12.r),
          borderSide: const BorderSide(color: Color(0xFFE0E0E0), width: 1.5),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12.r),
          borderSide: const BorderSide(
            color: Color(MyColors.primary),
            width: 1.5,
          ),
        ),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12.r)),
        suffixIcon: IconButton(
          onPressed: onToggle,
          icon: Icon(
            obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined,
            color: const Color(0xFF9E9E9E),
            size: 22,
          ),
        ),
      ),
    );
  }
}

// ── Sign in button ────────────────────────────────────────────────────────────
class _SignInButton extends StatelessWidget {
  final bool isLoading;
  final VoidCallback onTap;

  const _SignInButton({required this.isLoading, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      width: double.infinity,
      height: 54.h,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isLoading
              ? [
                  const Color(MyColors.primary).withValues(alpha: 0.7),
                  const Color(MyColors.primaryDeep).withValues(alpha: 0.7),
                ]
              : const [Color(MyColors.primary), Color(MyColors.primaryDeep)],
        ),
        borderRadius: BorderRadius.circular(14.r),
        boxShadow: isLoading
            ? []
            : [
                BoxShadow(
                  color: const Color(MyColors.primary).withValues(alpha: 0.35),
                  blurRadius: 12,
                  offset: const Offset(0, 5),
                ),
              ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14.r),
          onTap: isLoading ? null : onTap,
          child: Center(
            child: isLoading
                ? const SizedBox(
                    height: 22,
                    width: 22,
                    child: CircularProgressIndicator(
                      color: Color(MyColors.onPrimary),
                      strokeWidth: 2.5,
                    ),
                  )
                : Text(
                    'Sign in',
                    style: TextStyle(
                      fontSize: 16.sp,
                      fontWeight: FontWeight.w700,
                      color: const Color(MyColors.onPrimary),
                      letterSpacing: 0.2,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}
