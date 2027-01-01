import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../controllers/OrdersController.dart';
import '../models/order_model.dart';
import '../utils/app_colors.dart';
import '../utils/app_text_styles.dart';

/// Asks why an order could not be handed over, then reports it.
Future<void> showFailDeliverySheet(OrderModel order) => Get.bottomSheet<void>(
  FailDeliverySheet(
    code: order.code,
    onSubmit: (reason, note) =>
        Get.find<OrdersController>().reportFailed(order.id, reason, note),
  ),
  isScrollControlled: true,
  backgroundColor: const Color(MyColors.surface),
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
  ),
);

class FailDeliverySheet extends StatefulWidget {
  final String code;

  /// Returns true when the server took it.
  final Future<bool> Function(FailReason reason, String note) onSubmit;
  const FailDeliverySheet({
    super.key,
    required this.code,
    required this.onSubmit,
  });

  @override
  State<FailDeliverySheet> createState() => _FailDeliverySheetState();
}

class _FailDeliverySheetState extends State<FailDeliverySheet> {
  final _note = TextEditingController();
  FailReason? _reason;
  bool _sending = false;

  bool get _ready =>
      _reason != null &&
      (!_reason!.needsNote || _note.text.trim().isNotEmpty) &&
      !_sending;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _sending = true);
    final navigator = Navigator.of(context);
    await widget.onSubmit(_reason!, _note.text);
    // Refused or not, the order behind the sheet now shows its real state and
    // a message says what happened.
    if (mounted) navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    const red = Color(MyColors.error);
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(16.w, 20.h, 16.w, 16.h),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Could not deliver #${widget.code}?', style: AppText.h3),
            SizedBox(height: 6.h),
            Text(
              'This closes the order and cannot be undone. Call the customer '
              'first, and do not collect any cash.',
              style: AppText.small,
            ),
            SizedBox(height: 10.h),
            for (final reason in FailReason.values)
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                enabled: !_sending,
                selected: _reason == reason,
                selectedColor: red,
                leading: Icon(
                  _reason == reason
                      ? Icons.radio_button_checked_rounded
                      : Icons.radio_button_off_rounded,
                ),
                title: Text(reason.label, style: AppText.body),
                onTap: () => setState(() => _reason = reason),
              ),
            SizedBox(height: 6.h),
            TextField(
              controller: _note,
              enabled: !_sending,
              maxLength: 200,
              minLines: 1,
              maxLines: 3,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: _reason?.needsNote == true
                    ? 'What happened?'
                    : 'Note (optional)',
              ),
            ),
            SizedBox(height: 8.h),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _sending
                        ? null
                        : () => Navigator.of(context).pop(),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(MyColors.base),
                    ),
                    child: const Text('Go back'),
                  ),
                ),
                SizedBox(width: 12.w),
                Expanded(
                  child: ElevatedButton(
                    onPressed: _ready ? _submit : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: red,
                      foregroundColor: Colors.white,
                    ),
                    child: Text(_sending ? 'Sending…' : 'Close order'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
