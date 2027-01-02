import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../controllers/signup_controller.dart';
import '../services/session_service.dart';
import '../utils/Commons.dart';
import '../utils/app_colors.dart';
import '../utils/app_snackbar.dart';
import '../utils/app_text_styles.dart';
import '../widgets/info_card.dart';

const _documents = [
  ('licence_front', 'Driving licence (front)'),
  ('licence_back', 'Driving licence (back)'),
  ('character_certificate', 'Police character certificate'),
];

/// What the form sends to PUT /rider/profile, or the first problem with it.
({Map<String, dynamic>? details, String? problem}) readSignupForm({
  required String firstName,
  required String lastName,
  required String email,
  required String cnic,
  required String vehicleType,
  required String vehicleNumber,
}) {
  final first = firstName.trim();
  final mail = email.trim();
  final plate = vehicleNumber.trim();
  final problem = first.length < 2
      ? 'Enter your first name, as on your CNIC.'
      : mail.isNotEmpty && !Commons.isValidEmail(mail)
      ? 'Enter a valid email address, or leave it empty.'
      : cnic.replaceAll(RegExp(r'\D'), '').length != 13
      ? 'Enter your CNIC as 13 digits, like 42101-1234567-1.'
      : vehicleType != 'bicycle' && plate.isEmpty
      ? 'Enter your vehicle number, like KHI-4521.'
      : null;
  if (problem != null) return (details: null, problem: problem);
  return (
    details: {
      'first_name': first,
      'last_name': lastName.trim().isEmpty ? null : lastName.trim(),
      'email': mail.isEmpty ? null : mail,
      'cnic': cnic.replaceAll(RegExp(r'\D'), ''),
      'vehicle_type': vehicleType,
      'vehicle_number': plate.isEmpty ? null : plate,
    },
    problem: null,
  );
}

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  final controller = Get.find<SignupController>();
  final _user = SessionService.instance.user.value;
  late final _first = TextEditingController(text: _user?.firstName);
  late final _last = TextEditingController(text: _user?.lastName);
  late final _email = TextEditingController(text: _user?.email);
  late final _cnic = TextEditingController(text: controller.rider.value?.cnic);
  late final _plate = TextEditingController(
    text: controller.rider.value?.vehicleNumber,
  );
  late String _vehicle = controller.rider.value?.vehicleType ?? 'motorbike';

  @override
  void dispose() {
    for (final c in [_first, _last, _email, _cnic, _plate]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _send({required bool submit}) async {
    FocusScope.of(context).unfocus();
    final form = readSignupForm(
      firstName: _first.text,
      lastName: _last.text,
      email: _email.text,
      cnic: _cnic.text,
      vehicleType: _vehicle,
      vehicleNumber: _plate.text,
    );
    final problem =
        form.problem ??
        (submit
            ? await controller.submit(form.details!)
            : await controller.saveDetails(form.details!));
    if (!mounted) return;
    if (problem != null) {
      AppSnack.error('Not sent yet', problem);
      return;
    }
    Navigator.of(context).pop();
    AppSnack.success(
      submit ? 'Sent to Hungeri' : 'Saved',
      submit
          ? controller.rider.value?.approvalMessage ?? ''
          : 'Finish and send it when you are ready.',
    );
  }

  Future<void> _upload(String type) async {
    final source = await showModalBottomSheet<DocumentSource>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (value, icon, label) in [
              (
                DocumentSource.camera,
                Icons.photo_camera_outlined,
                'Take a photo',
              ),
              (
                DocumentSource.gallery,
                Icons.photo_library_outlined,
                'Choose a photo',
              ),
              (
                DocumentSource.pdf,
                Icons.picture_as_pdf_outlined,
                'Choose a PDF',
              ),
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
    if (source == null) return;
    final problem = await controller.upload(type, source);
    if (problem != null && mounted) AppSnack.error('Not uploaded', problem);
  }

  Widget _field(
    TextEditingController c,
    String label, {
    TextInputType? keyboard,
    List<TextInputFormatter>? formatters,
    TextCapitalization capitalization = TextCapitalization.none,
  }) => Padding(
    padding: EdgeInsets.only(top: 12.h),
    child: TextField(
      controller: c,
      keyboardType: keyboard,
      inputFormatters: formatters,
      textCapitalization: capitalization,
      decoration: InputDecoration(labelText: label),
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Rider sign-up')),
    body: Obx(() {
      final rider = controller.rider.value;
      final busy = controller.saving.value;
      if (rider == null) {
        return const Center(child: CircularProgressIndicator());
      }
      // Sent or approved while the screen was open: nothing to edit.
      if (!rider.canEdit) {
        return Padding(
          padding: EdgeInsets.all(24.r),
          child: Text(rider.approvalMessage, style: AppText.body),
        );
      }
      final reason = rider.rejectionReason;
      return ListView(
        padding: EdgeInsets.all(16.r),
        children: [
          if (rider.approvalStatus == 'rejected' && reason != null) ...[
            InfoCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Hungeri sent this back', style: AppText.bodyMid),
                  SizedBox(height: 4.h),
                  Text(reason, style: AppText.small),
                ],
              ),
            ),
            SizedBox(height: 12.h),
          ],
          InfoCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Your details', style: AppText.h3),
                _field(
                  _first,
                  'First name, as on your CNIC',
                  capitalization: TextCapitalization.words,
                ),
                _field(
                  _last,
                  'Last name',
                  capitalization: TextCapitalization.words,
                ),
                _field(
                  _email,
                  'Email (optional)',
                  keyboard: TextInputType.emailAddress,
                ),
                _field(
                  _cnic,
                  'CNIC number',
                  keyboard: TextInputType.number,
                  formatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9-]')),
                    LengthLimitingTextInputFormatter(15),
                  ],
                ),
                SizedBox(height: 14.h),
                Wrap(
                  spacing: 8.w,
                  children: [
                    for (final (value, label) in const [
                      ('motorbike', 'Motorbike'),
                      ('bicycle', 'Bicycle'),
                      ('car', 'Car'),
                    ])
                      ChoiceChip(
                        label: Text(label),
                        selected: _vehicle == value,
                        onSelected: (_) => setState(() => _vehicle = value),
                      ),
                  ],
                ),
                if (_vehicle != 'bicycle')
                  _field(
                    _plate,
                    'Vehicle number, like KHI-4521',
                    capitalization: TextCapitalization.characters,
                    formatters: [LengthLimitingTextInputFormatter(20)],
                  ),
              ],
            ),
          ),
          SizedBox(height: 12.h),
          InfoCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Documents', style: AppText.h3),
                SizedBox(height: 4.h),
                Text('A clear photo or PDF, up to 2 MB.', style: AppText.small),
                for (final (type, label) in _documents)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: controller.uploading.value == type
                        ? SizedBox(
                            width: 22.w,
                            height: 22.w,
                            child: const CircularProgressIndicator(
                              strokeWidth: 2,
                            ),
                          )
                        : Icon(
                            rider.document(type) != null
                                ? Icons.check_circle_rounded
                                : Icons.upload_file_rounded,
                            color: Color(
                              rider.document(type) != null
                                  ? MyColors.success
                                  : MyColors.textMute,
                            ),
                          ),
                    title: Text(label, style: AppText.small),
                    subtitle: rider.document(type) == null
                        ? null
                        : Text(
                            rider.document(type)!.fileName,
                            style: AppText.caption,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                    trailing: TextButton(
                      onPressed: busy ? null : () => _upload(type),
                      child: Text(
                        rider.document(type) == null ? 'Add' : 'Replace',
                      ),
                    ),
                  ),
              ],
            ),
          ),
          SizedBox(height: 16.h),
          ElevatedButton(
            onPressed: busy ? null : () => _send(submit: true),
            child: const Text('Send for review'),
          ),
          TextButton(
            onPressed: busy ? null : () => _send(submit: false),
            child: const Text('Save and finish later'),
          ),
        ],
      );
    }),
  );
}
