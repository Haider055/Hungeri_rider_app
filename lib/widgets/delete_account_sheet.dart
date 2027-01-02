import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../utils/app_colors.dart';
import '../utils/app_text_styles.dart';
import '../utils/money.dart';

/// What Hungeri and the rider still owe each other, in rupees.
typedef RiderDebts = ({double cashInHand, double earningsDue});

/// Explains what deleting does, then asks for the password. Riders who still
/// hold cash are told to hand it over; the server refuses them too.
class DeleteAccountSheet extends StatefulWidget {
  /// Null when it could not be read.
  final Future<RiderDebts?> Function() loadDebts;

  /// Null when the account is gone, or the message to show.
  final Future<String?> Function(String password) onDelete;
  const DeleteAccountSheet({
    super.key,
    required this.loadDebts,
    required this.onDelete,
  });

  @override
  State<DeleteAccountSheet> createState() => _DeleteAccountSheetState();
}

class _DeleteAccountSheetState extends State<DeleteAccountSheet> {
  final _password = TextEditingController();
  RiderDebts? _debts;
  bool _loading = true;
  bool _deleting = false;
  String? _problem;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final debts = await widget.loadDebts();
    if (!mounted) return;
    setState(() {
      _debts = debts;
      _loading = false;
    });
  }

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    setState(() {
      _deleting = true;
      _problem = null;
    });
    final problem = await widget.onDelete(_password.text);
    // Deleted: the sign-in screen has replaced this one.
    if (!mounted) return;
    setState(() {
      _deleting = false;
      _problem = problem;
    });
  }

  Widget _text(String text, {Color? color}) => Padding(
    padding: EdgeInsets.only(top: 8.h),
    child: Text(
      text,
      style: color == null
          ? AppText.small
          : AppText.small.copyWith(color: color),
    ),
  );

  @override
  Widget build(BuildContext context) {
    const red = Color(MyColors.error);
    final cash = _debts?.cashInHand ?? 0;
    final due = _debts?.earningsDue ?? 0;
    final owesCash = cash > 0;
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          16.w,
          20.h,
          16.w,
          16.h + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              owesCash ? 'Hand over your cash first' : 'Delete your account?',
              style: AppText.h3,
            ),
            if (_loading)
              Padding(
                padding: EdgeInsets.all(24.r),
                child: const Center(child: CircularProgressIndicator()),
              )
            else if (owesCash)
              _text(
                'You still hold ${formatMoney(cash)} in cash for Hungeri. '
                'Hand it over, then you can delete your account.',
              )
            else ...[
              _text(
                'Your details and documents are deleted and you are signed '
                'out. This cannot be undone.',
              ),
              if (due > 0)
                _text(
                  'Hungeri still owes you ${formatMoney(due)}. Collect it '
                  'first, because it cannot be paid after you delete.',
                  color: red,
                )
              else if (_debts == null)
                _text(
                  'If Hungeri still owes you money, collect it first. It '
                  'cannot be paid after you delete.',
                ),
              SizedBox(height: 12.h),
              TextField(
                controller: _password,
                enabled: !_deleting,
                obscureText: true,
                onChanged: (_) => setState(() => _problem = null),
                decoration: const InputDecoration(
                  labelText: 'Your password, to confirm',
                ),
              ),
            ],
            if (_problem != null) _text(_problem!, color: red),
            SizedBox(height: 16.h),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _deleting
                        ? null
                        : () => Navigator.of(context).pop(),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(MyColors.base),
                    ),
                    child: Text(owesCash ? 'Close' : 'Keep account'),
                  ),
                ),
                if (!_loading && !owesCash) ...[
                  SizedBox(width: 12.w),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: _deleting || _password.text.isEmpty
                          ? null
                          : _delete,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: red,
                        foregroundColor: Colors.white,
                      ),
                      child: Text(_deleting ? 'Deleting…' : 'Delete'),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
