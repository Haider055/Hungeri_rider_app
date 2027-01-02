import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../utils/app_colors.dart';
import '../utils/app_text_styles.dart';

class InfoCard extends StatelessWidget {
  final Widget child;
  const InfoCard({super.key, required this.child});

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: EdgeInsets.all(16.r),
    decoration: BoxDecoration(
      color: const Color(MyColors.surface),
      borderRadius: BorderRadius.circular(16.r),
      border: Border.all(color: const Color(MyColors.border)),
    ),
    child: child,
  );
}

class LabelledValue extends StatelessWidget {
  final String label;
  final String value;
  const LabelledValue(this.label, this.value, {super.key});

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(child: Text(label, style: AppText.small)),
      Text(
        value,
        style: AppText.small.copyWith(
          color: const Color(MyColors.base),
          fontWeight: FontWeight.w600,
        ),
      ),
    ],
  );
}
