import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../controllers/OrdersController.dart';
import '../services/location_service.dart';
import '../utils/app_colors.dart';

/// Explains the location use before the phone asks. Google Play wants this
/// wording, including "in the background", shown before the system prompt.
/// Returns true when the rider agrees.
Future<bool> explainLocation() async =>
    await Get.dialog<bool>(
      AlertDialog(
        title: const Text('Share your location while working'),
        content: const Text(
          'Hungeri Rider collects your location while you are online or '
          'carrying an order, even when the app is closed from view or you are '
          'using Google Maps.\n\n'
          'It is used to show customers where their order is, to show how far '
          'you are from a restaurant, and to help Hungeri find the nearest '
          'rider. It stops when you go offline with no order in hand.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(Get.overlayContext!).pop(false),
            child: const Text('Not now'),
          ),
          TextButton(
            onPressed: () => Navigator.of(Get.overlayContext!).pop(true),
            child: const Text('Continue'),
          ),
        ],
      ),
    ) ??
    false;

/// Says why the location is not being shared, and fixes it on a tap.
class LocationBanner extends StatelessWidget {
  final OrdersController controller;
  const LocationBanner({super.key, required this.controller});

  Future<void> _fix(LocationIssue issue) async {
    if (issue == LocationIssue.denied) {
      if (await explainLocation()) await controller.allowLocation();
    } else {
      // Coming back from settings resumes the app, which tries again.
      await LocationService.instance.openSettings();
    }
  }

  @override
  Widget build(BuildContext context) => Obx(() {
    final issue = LocationService.instance.issue.value;
    if (issue == LocationIssue.none) return const SizedBox.shrink();
    return Padding(
      padding: EdgeInsets.only(top: 10.h),
      child: Material(
        color: Colors.white.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(14.r),
        child: InkWell(
          borderRadius: BorderRadius.circular(14.r),
          onTap: () => _fix(issue),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 10.h),
            child: Row(
              children: [
                Icon(
                  Icons.location_off_outlined,
                  size: 18.sp,
                  color: const Color(MyColors.onPrimary),
                ),
                SizedBox(width: 10.w),
                Expanded(
                  child: Text(
                    issue == LocationIssue.serviceOff
                        ? "Your phone's location is off. Customers can't see "
                              'you coming. Tap to turn it on.'
                        : "Location isn't shared, so customers can't see you "
                              'coming. Tap to allow it.',
                    style: TextStyle(
                      fontSize: 12.sp,
                      fontWeight: FontWeight.w600,
                      color: const Color(MyColors.onPrimary),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  });
}
