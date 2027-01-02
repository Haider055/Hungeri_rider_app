import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../controllers/OrdersController.dart';
import '../models/order_model.dart';
import '../utils/app_colors.dart';
import '../utils/app_text_styles.dart';
import '../utils/money.dart';
import '../utils/order_status_ui.dart';
import '../widgets/fail_delivery_sheet.dart';
import '../widgets/hungeri_logo.dart';
import 'dashboard_screen.dart' show confirmHandBack;
import '../utils/app_snackbar.dart';

final DateFormat _dateFmt = DateFormat('MMM d, yyyy • h:mm a');

Future<void> _call(String phone) async {
  final sanitized = phone.replaceAll(RegExp(r'[^0-9+]'), '');
  final uri = Uri(scheme: 'tel', path: sanitized);
  if (await canLaunchUrl(uri)) {
    await launchUrl(uri);
  }
}

Future<void> _openMap(double lat, double lng) async {
  final uri = Uri.https('www.google.com', '/maps/search/', {
    'api': '1',
    'query': '$lat,$lng',
  });
  if (await canLaunchUrl(uri)) {
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}

/// "Customer refused the order. Gate was locked", or null while it is going.
String? _whyEnded(OrderModel o) {
  final parts = [
    ?cancellationLabel(o.cancellationReason),
    if (o.cancellationNote?.isNotEmpty == true) o.cancellationNote!,
  ];
  return parts.isEmpty ? null : parts.join('. ');
}

class OrderDetailScreen extends StatefulWidget {
  const OrderDetailScreen({super.key});

  @override
  State<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends State<OrderDetailScreen> {
  final controller = Get.find<OrdersController>();
  final String orderId = Get.arguments as String;
  bool _seen = false;
  Worker? _watch;

  @override
  void initState() {
    super.initState();
    controller.loadOne(orderId);
    // Staff reassigned it (or it was handed back) while open: close the screen.
    _watch = ever(controller.orders, (_) async {
      final present = controller.byId(orderId) != null;
      if (present) _seen = true;
      if (_seen && !present && mounted) {
        _seen = false;
        // It also leaves the list when it is cancelled. That one is still ours,
        // so show how it ended instead of closing the screen.
        if (!controller.busy.contains(orderId)) {
          await controller.loadOne(orderId);
          if (!mounted) return;
          if (controller.byId(orderId) != null) {
            _seen = true;
            return;
          }
        }
        // Not Get.back(): with a snackbar showing it only closes the snackbar.
        Navigator.of(context).pop();
        // busy means the rider handed it back themselves; that has its own toast.
        if (!controller.busy.contains(orderId)) {
          AppSnack.info(
            'Order removed',
            'This order is no longer assigned to you.',
          );
        }
      }
    });
  }

  @override
  void dispose() {
    _watch?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(MyColors.scaffold),
      appBar: AppBar(
        backgroundColor: const Color(MyColors.scaffold),
        elevation: 0,
        title: Obx(() {
          final order = controller.byId(orderId);
          return Text(
            order != null ? '#${order.code}' : 'Order',
            style: AppText.h3,
          );
        }),
        iconTheme: const IconThemeData(color: Color(MyColors.base)),
        actions: [
          Padding(
            padding: EdgeInsets.only(right: 16.w),
            child: HungeriLogo(height: 22.h),
          ),
        ],
      ),
      body: Obx(() {
        final order = controller.byId(orderId);
        if (order == null) {
          return const Center(
            child: CircularProgressIndicator(color: Color(MyColors.primary)),
          );
        }

        return RefreshIndicator(
          color: const Color(MyColors.primary),
          onRefresh: () => controller.loadOne(orderId),
          child: _FadeSlideIn(
            key: ValueKey(order.id),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 20.h),
              children: [
                _StatusBanner(order: order),
                if (_whyEnded(order) case final why?) ...[
                  SizedBox(height: 12.h),
                  _InfoRow(icon: Icons.info_outline_rounded, label: why),
                ],
                if (order.scheduledFor != null) ...[
                  SizedBox(height: 12.h),
                  _InfoRow(
                    icon: Icons.event_rounded,
                    label:
                        'Scheduled for ${_dateFmt.format(order.scheduledFor!)}',
                  ),
                ],
                if (order.isCashToCollect) ...[
                  SizedBox(height: 16.h),
                  _CashCard(amount: order.cashToCollect),
                ],
                SizedBox(height: 16.h),
                _EarningCard(order: order),
                SizedBox(height: 16.h),
                _SectionCard(
                  title: 'Pickup — Restaurant',
                  child: Column(
                    children: [
                      _InfoRow(
                        icon: Icons.storefront_rounded,
                        label: order.restaurantName,
                      ),
                      SizedBox(height: 10.h),
                      _InfoRow(
                        icon: Icons.location_on_outlined,
                        label: order.restaurantAddress,
                        trailing: _MapButton(
                          onTap: () => _openMap(
                            order.restaurantLat,
                            order.restaurantLng,
                          ),
                        ),
                      ),
                      if (order.restaurantPhone.isNotEmpty) ...[
                        SizedBox(height: 10.h),
                        _InfoRow(
                          icon: Icons.call_outlined,
                          label: order.restaurantPhone,
                          trailing: _CallButton(
                            onTap: () => _call(order.restaurantPhone),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                SizedBox(height: 16.h),
                _SectionCard(
                  title: 'Drop-off — Customer',
                  child: Column(
                    children: [
                      _InfoRow(
                        icon: Icons.person_outline_rounded,
                        label: order.customerName,
                      ),
                      SizedBox(height: 10.h),
                      _InfoRow(
                        icon: Icons.location_on_outlined,
                        label: order.deliveryAddress,
                        trailing: _MapButton(
                          onTap: () =>
                              _openMap(order.deliveryLat, order.deliveryLng),
                        ),
                      ),
                      if (order.customerPhone.isNotEmpty) ...[
                        SizedBox(height: 10.h),
                        _InfoRow(
                          icon: Icons.call_outlined,
                          label: order.customerPhone,
                          trailing: _CallButton(
                            onTap: () => _call(order.customerPhone),
                          ),
                        ),
                      ],
                      if (order.deliveryNotes?.isNotEmpty == true) ...[
                        SizedBox(height: 10.h),
                        _InfoRow(
                          icon: Icons.sticky_note_2_outlined,
                          label: order.deliveryNotes!,
                        ),
                      ],
                    ],
                  ),
                ),
                SizedBox(height: 16.h),
                _SectionCard(
                  title: 'Items (${order.itemCount})',
                  child: Column(
                    children: [
                      for (final item in order.items) ...[
                        _ItemRow(item: item),
                        if (item != order.items.last) SizedBox(height: 10.h),
                      ],
                    ],
                  ),
                ),
                SizedBox(height: 16.h),
                _SectionCard(
                  title: 'Payment',
                  child: Column(
                    children: [
                      _InfoRow(
                        icon: Icons.payments_outlined,
                        label: order.paymentLabel,
                      ),
                      SizedBox(height: 10.h),
                      _InfoRow(
                        icon: Icons.receipt_long_rounded,
                        label: 'Order total ${formatMoney(order.total)}',
                      ),
                    ],
                  ),
                ),
                SizedBox(height: 16.h),
                _SectionCard(
                  title: 'Timeline',
                  child: Column(
                    children: [
                      for (final (label, at) in [
                        ('Assigned', order.assignedAt),
                        ('Promised by', order.promisedAt),
                        ('Accepted', order.acceptedAt),
                        ('Ready', order.readyAt),
                        ('Picked up', order.pickedUpAt),
                        ('Delivered', order.deliveredAt),
                        (
                          order.deliveryFailed
                              ? 'Not delivered'
                              : order.status == OrderStatus.rejected
                              ? 'Rejected'
                              : 'Cancelled',
                          order.cancelledAt,
                        ),
                      ])
                        if (at != null)
                          Padding(
                            padding: EdgeInsets.only(bottom: 8.h),
                            child: _InfoRow(
                              icon: Icons.access_time_rounded,
                              label: '$label  ${_dateFmt.format(at)}',
                            ),
                          ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      }),
      bottomNavigationBar: Obx(() {
        final order = controller.byId(orderId);
        if (order == null || order.isFinal) return const SizedBox.shrink();
        final busy = controller.busy.contains(order.id);
        if (order.awaitingResponse) {
          return _AcceptHandBackBar(order: order, busy: busy);
        }
        return _StatusAdvanceBar(order: order, busy: busy);
      }),
    );
  }
}

class _StatusBanner extends StatefulWidget {
  final OrderModel order;
  const _StatusBanner({required this.order});

  @override
  State<_StatusBanner> createState() => _StatusBannerState();
}

class _StatusBannerState extends State<_StatusBanner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  bool get _isPulsing => widget.order.awaitingResponse;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ui = orderStatusUi(widget.order);
    final color = ui.color;
    return Container(
      padding: EdgeInsets.all(14.r),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(16.r),
      ),
      child: Row(
        children: [
          if (_isPulsing)
            AnimatedBuilder(
              animation: _ctrl,
              builder: (context, child) => Transform.scale(
                scale: 1 + Curves.easeInOut.transform(_ctrl.value) * 0.15,
                child: child,
              ),
              child: Icon(ui.icon, color: color, size: 22.sp),
            )
          else
            Icon(ui.icon, color: color, size: 22.sp),
          SizedBox(width: 10.w),
          Expanded(
            child: Text(
              ui.banner,
              style: TextStyle(
                fontSize: 14.sp,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Cash to take at the door — shown big, per the API guide.
class _CashCard extends StatelessWidget {
  final double amount;
  const _CashCard({required this.amount});

  @override
  Widget build(BuildContext context) {
    const color = Color(MyColors.warning);
    return Container(
      padding: EdgeInsets.all(16.r),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Icon(Icons.payments_rounded, color: color, size: 26.sp),
          SizedBox(width: 12.w),
          Expanded(
            child: Text(
              'Collect in cash',
              style: AppText.bodyMid.copyWith(color: color),
            ),
          ),
          Text(
            formatMoney(amount),
            style: TextStyle(
              fontSize: 24.sp,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _EarningCard extends StatelessWidget {
  final OrderModel order;
  const _EarningCard({required this.order});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(16.r),
      decoration: BoxDecoration(
        color: const Color(MyColors.primary).withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(
          color: const Color(MyColors.primary).withValues(alpha: 0.2),
        ),
      ),
      child: Row(
        children: [
          Icon(
            Icons.account_balance_wallet_rounded,
            color: const Color(MyColors.primaryText),
            size: 22.sp,
          ),
          SizedBox(width: 10.w),
          Text('You earn', style: AppText.bodyMid),
          const Spacer(),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: order.riderFee),
            duration: const Duration(milliseconds: 700),
            curve: Curves.easeOutCubic,
            builder: (_, v, __) => Text(
              formatMoneyAnimated(v, order.riderFee),
              style: AppText.price,
            ),
          ),
        ],
      ),
    );
  }
}

class _ItemRow extends StatelessWidget {
  final OrderItemModel item;
  const _ItemRow({required this.item});

  @override
  Widget build(BuildContext context) {
    final extras = [
      ...item.options,
      if (item.notes?.isNotEmpty == true) 'Note: ${item.notes}',
    ];
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: EdgeInsets.symmetric(horizontal: 7.w, vertical: 2.h),
          decoration: BoxDecoration(
            color: const Color(MyColors.primary).withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(6.r),
          ),
          child: Text(
            '${item.qty}x',
            style: TextStyle(
              fontSize: 12.sp,
              fontWeight: FontWeight.w700,
              color: const Color(MyColors.primaryText),
            ),
          ),
        ),
        SizedBox(width: 10.w),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(item.name, style: AppText.body),
              if (extras.isNotEmpty) ...[
                SizedBox(height: 2.h),
                Text(extras.join(' • '), style: AppText.caption),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _SectionCard extends StatelessWidget {
  final String title;
  final Widget child;
  const _SectionCard({required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(16.r),
      decoration: BoxDecoration(
        color: const Color(MyColors.surface),
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: const Color(MyColors.border)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: AppText.h3),
          SizedBox(height: 12.h),
          child,
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final Widget? trailing;
  const _InfoRow({required this.icon, required this.label, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16.sp, color: const Color(MyColors.textMute)),
        SizedBox(width: 10.w),
        Expanded(child: Text(label, style: AppText.body)),
        if (trailing != null) ...[SizedBox(width: 10.w), trailing!],
      ],
    );
  }
}

class _CallButton extends StatelessWidget {
  final VoidCallback onTap;
  const _CallButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(MyColors.primary).withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(10.r),
      child: InkWell(
        borderRadius: BorderRadius.circular(10.r),
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.all(8.r),
          child: Icon(
            Icons.call_rounded,
            size: 16.sp,
            color: const Color(MyColors.primaryText),
          ),
        ),
      ),
    );
  }
}

class _MapButton extends StatelessWidget {
  final VoidCallback onTap;
  const _MapButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(MyColors.primary).withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(10.r),
      child: InkWell(
        borderRadius: BorderRadius.circular(10.r),
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.all(8.r),
          child: Icon(
            Icons.directions_rounded,
            size: 16.sp,
            color: const Color(MyColors.primaryText),
          ),
        ),
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  final Widget child;
  const _BottomBar({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 20.h),
      decoration: BoxDecoration(
        color: const Color(MyColors.surface),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 12,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(top: false, child: child),
    );
  }
}

Widget _spinner(Color color) => SizedBox(
  width: 18.w,
  height: 18.w,
  child: CircularProgressIndicator(strokeWidth: 2, color: color),
);

class _AcceptHandBackBar extends StatelessWidget {
  final OrderModel order;
  final bool busy;
  const _AcceptHandBackBar({required this.order, required this.busy});

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<OrdersController>();
    return _BottomBar(
      child: Row(
        children: [
          if (order.can.decline)
            Expanded(
              child: OutlinedButton(
                onPressed: busy ? null : () => confirmHandBack(order),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(MyColors.error),
                  side: const BorderSide(color: Color(MyColors.error)),
                  padding: EdgeInsets.symmetric(vertical: 13.h),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                ),
                child: const Text('Hand back'),
              ),
            ),
          if (order.can.decline && order.can.accept) SizedBox(width: 12.w),
          if (order.can.accept)
            Expanded(
              child: ElevatedButton(
                onPressed: busy ? null : () => controller.acceptOrder(order.id),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(MyColors.primary),
                  foregroundColor: const Color(MyColors.onPrimary),
                  disabledBackgroundColor: const Color(
                    MyColors.primary,
                  ).withValues(alpha: 0.6),
                  padding: EdgeInsets.symmetric(vertical: 13.h),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                ),
                child: busy
                    ? _spinner(const Color(MyColors.onPrimary))
                    : const Text('Accept'),
              ),
            ),
        ],
      ),
    );
  }
}

class _StatusAdvanceBar extends StatelessWidget {
  final OrderModel order;
  final bool busy;
  const _StatusAdvanceBar({required this.order, required this.busy});

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<OrdersController>();
    final (
      String label,
      IconData icon,
      Color color,
      VoidCallback? onTap,
    ) = order.can.deliver
        ? (
            'Mark delivered',
            Icons.task_alt_rounded,
            const Color(MyColors.delivered),
            () => controller.markDelivered(order.id),
          )
        : order.can.pickUp
        ? (
            'Mark picked up',
            Icons.shopping_bag_outlined,
            const Color(MyColors.pickedUp),
            () => controller.markPickedUp(order.id),
          )
        : (
            order.status == OrderStatus.pending
                ? 'Waiting for restaurant to accept'
                : 'Waiting for restaurant to mark ready',
            Icons.hourglass_top_rounded,
            const Color(MyColors.textMute),
            null,
          );

    return _BottomBar(
      child: Row(
        children: [
          if (order.can.decline) ...[
            OutlinedButton(
              onPressed: busy ? null : () => confirmHandBack(order),
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(MyColors.error),
                side: const BorderSide(color: Color(MyColors.error)),
                padding: EdgeInsets.symmetric(vertical: 13.h, horizontal: 14.w),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12.r),
                ),
              ),
              child: const Text('Hand back'),
            ),
            SizedBox(width: 12.w),
          ],
          if (order.can.fail) ...[
            OutlinedButton(
              onPressed: busy ? null : () => showFailDeliverySheet(order),
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(MyColors.error),
                side: const BorderSide(color: Color(MyColors.error)),
                padding: EdgeInsets.symmetric(vertical: 13.h, horizontal: 14.w),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12.r),
                ),
              ),
              child: const Text('Could not deliver'),
            ),
            SizedBox(width: 12.w),
          ],
          Expanded(
            child: ElevatedButton.icon(
              onPressed: busy ? null : onTap,
              icon: busy ? _spinner(color) : Icon(icon, size: 18.sp),
              label: Text(label, textAlign: TextAlign.center),
              style: ElevatedButton.styleFrom(
                backgroundColor: color,
                foregroundColor: Colors.white,
                disabledBackgroundColor: color.withValues(alpha: 0.15),
                disabledForegroundColor: const Color(MyColors.textMute),
                padding: EdgeInsets.symmetric(vertical: 13.h),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12.r),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Fade + slide entrance for the order detail content ──────────────────────
class _FadeSlideIn extends StatefulWidget {
  final Widget child;
  const _FadeSlideIn({super.key, required this.child});

  @override
  State<_FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<_FadeSlideIn>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 380),
  )..forward();
  late final Animation<double> _fade = CurvedAnimation(
    parent: _ctrl,
    curve: Curves.easeOutCubic,
  );
  late final Animation<Offset> _slide = Tween<Offset>(
    begin: const Offset(0, 0.04),
    end: Offset.zero,
  ).animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeOutCubic));

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _fade,
      child: SlideTransition(position: _slide, child: widget.child),
    );
  }
}
