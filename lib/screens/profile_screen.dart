import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';

import '../controllers/profile_controller.dart';
import '../utils/Commons.dart';
import '../utils/app_colors.dart';
import '../utils/app_snackbar.dart';
import '../utils/app_text_styles.dart';
import '../widgets/delete_account_sheet.dart';
import '../widgets/info_card.dart';
import '../widgets/user_avatar.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final controller = Get.find<ProfileController>();
  late final _first = TextEditingController(
    text: controller.user.value?.firstName,
  );
  late final _last = TextEditingController(
    text: controller.user.value?.lastName,
  );
  late final _email = TextEditingController(text: controller.user.value?.email);
  final _emailPassword = TextEditingController();
  final _current = TextEditingController();
  final _new = TextEditingController();
  final _confirm = TextEditingController();

  bool get _emailChanged =>
      _email.text.trim() != (controller.user.value?.email ?? '');

  @override
  void dispose() {
    for (final c in [
      _first,
      _last,
      _email,
      _emailPassword,
      _current,
      _new,
      _confirm,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  void _report(String? problem, String done) {
    if (!mounted) return;
    problem == null
        ? AppSnack.success('Saved', done)
        : AppSnack.error('Not saved', problem);
  }

  Future<void> _saveDetails() async {
    FocusScope.of(context).unfocus();
    final email = _email.text.trim();
    final problem = _first.text.trim().isEmpty
        ? 'Enter your first name.'
        : email.isNotEmpty && !Commons.isValidEmail(email)
        ? 'Enter a valid email address.'
        : await controller.saveDetails(
            firstName: _first.text.trim(),
            lastName: _last.text.trim(),
            email: email,
            currentPassword: _emailPassword.text,
          );
    if (problem == null) _emailPassword.clear();
    _report(problem, 'Your details are updated.');
  }

  Future<void> _changePassword() async {
    FocusScope.of(context).unfocus();
    final problem = _new.text.length < 8
        ? 'Use at least 8 characters for the new password.'
        : _new.text != _confirm.text
        ? 'The two new passwords are not the same.'
        : await controller.changePassword(
            current: _current.text,
            password: _new.text,
            confirmation: _confirm.text,
          );
    if (problem == null) {
      _current.clear();
      _new.clear();
      _confirm.clear();
    }
    _report(problem, 'Password changed. Your other devices are signed out.');
  }

  Future<void> _photo() async {
    final hasPhoto = controller.user.value?.avatarUrl?.isNotEmpty == true;
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (value, icon, label) in [
              ('camera', Icons.photo_camera_outlined, 'Take a photo'),
              ('gallery', Icons.photo_library_outlined, 'Choose a photo'),
              if (hasPhoto)
                ('remove', Icons.delete_outline_rounded, 'Remove photo'),
            ])
              ListTile(
                leading: Icon(icon),
                title: Text(label),
                onTap: () => Navigator.of(context).pop(value),
              ),
          ],
        ),
      ),
    );
    if (choice == null) return;
    final before = controller.user.value?.avatarUrl;
    final problem = choice == 'remove'
        ? await controller.removePhoto()
        : await controller.changePhoto(
            choice == 'camera' ? ImageSource.camera : ImageSource.gallery,
          );
    // Closing the picker changes nothing, so say nothing.
    if (problem == null && controller.user.value?.avatarUrl == before) return;
    _report(problem, 'Your photo is updated.');
  }

  Future<void> _signOutEverywhere() async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Sign out of all devices?'),
        content: const Text('This phone is signed out too.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Sign out'),
          ),
        ],
      ),
    );
    if (sure != true) return;
    final problem = await controller.signOutEverywhere();
    if (problem != null) _report(problem, '');
  }

  Future<void> _deleteAccount() => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: const Color(MyColors.surface),
    builder: (_) => DeleteAccountSheet(
      loadDebts: controller.debts,
      onDelete: controller.deleteAccount,
    ),
  );

  Widget _field(
    TextEditingController c,
    String label, {
    bool secret = false,
    TextInputType? keyboard,
  }) => Padding(
    padding: EdgeInsets.only(top: 12.h),
    child: TextField(
      controller: c,
      obscureText: secret,
      keyboardType: keyboard,
      autocorrect: !secret && keyboard == null,
      onChanged: (_) => setState(() {}),
      decoration: InputDecoration(labelText: label),
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Profile')),
    body: Obx(() {
      final user = controller.user.value;
      final busy = controller.busy.value;
      if (user == null) return const SizedBox.shrink();
      return ListView(
        padding: EdgeInsets.all(16.r),
        children: [
          Center(
            child: GestureDetector(
              onTap: busy ? null : _photo,
              child: Column(
                children: [
                  UserAvatar(name: user.name, url: user.avatarUrl, size: 84.w),
                  SizedBox(height: 8.h),
                  Text(
                    'Change photo',
                    style: AppText.small.copyWith(
                      color: const Color(MyColors.primaryText),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
          SizedBox(height: 16.h),
          InfoCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Your details', style: AppText.h3),
                SizedBox(height: 8.h),
                LabelledValue('Phone', user.phone),
                Text(
                  'To change your phone number, contact Hungeri.',
                  style: AppText.caption,
                ),
                _field(_first, 'First name'),
                _field(_last, 'Last name'),
                _field(_email, 'Email', keyboard: TextInputType.emailAddress),
                if (_emailChanged)
                  _field(
                    _emailPassword,
                    'Current password, to change your email',
                    secret: true,
                  ),
                SizedBox(height: 14.h),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: busy ? null : _saveDetails,
                    child: const Text('Save details'),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: 16.h),
          InfoCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Change password', style: AppText.h3),
                _field(_current, 'Current password', secret: true),
                _field(_new, 'New password', secret: true),
                _field(_confirm, 'New password again', secret: true),
                SizedBox(height: 14.h),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: busy ? null : _changePassword,
                    child: const Text('Change password'),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: 16.h),
          TextButton(
            onPressed: busy ? null : _signOutEverywhere,
            style: TextButton.styleFrom(
              foregroundColor: const Color(MyColors.error),
            ),
            child: const Text('Sign out of all devices'),
          ),
          TextButton(
            onPressed: busy ? null : _deleteAccount,
            style: TextButton.styleFrom(
              foregroundColor: const Color(MyColors.error),
            ),
            child: const Text('Delete account'),
          ),
        ],
      );
    }),
  );
}
