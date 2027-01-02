import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import '../controllers/OrdersController.dart';
import '../models/order_model.dart';
import '../services/location_service.dart';
import '../services/session_service.dart';
import '../utils/app_colors.dart';
import '../utils/app_routes.dart';
import '../utils/app_text_styles.dart';
import '../utils/money.dart';
import '../utils/order_status_ui.dart';
import '../widgets/fail_delivery_sheet.dart';
import '../widgets/hungeri_logo.dart';
import '../widgets/location_banner.dart';
import '../widgets/user_avatar.dart';

String _km(double km) => '${km < 10 ? km.toStringAsFixed(1) : km.round()} km';

String _timeAgo(DateTime dt) {
  final diff = DateTime.now().difference(dt);
  if (diff.inMinutes < 1) return 'Just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
  if (diff.inHours < 24) return '${diff.inHours} hr ago';
  return '${diff.inDays} day${diff.inDays > 1 ? 's' : ''} ago';
}

String _greetingWord() {
  final hour = DateTime.now().hour;
  if (hour < 12) return 'Good morning';
  if (hour < 17) return 'Good afternoon';
  return 'Good evening';
}

enum _OrdersKind { incoming, active, history }

/// The next step for an in-progress delivery, driven by the server's `can`.
/// A null action means the rider has to wait (e.g. restaurant not ready).
(String, IconData, Color, Future<void> Function()?) _nextStep(
  OrderModel order,
  OrdersController c,
) {
  if (order.can.deliver) {
    return (
      'Mark delivered',
      Icons.task_alt_rounded,
      const Color(MyColors.delivered),
      () => c.markDelivered(order.id),
    );
  }
  if (order.can.pickUp) {
    return (
      'Mark picked up',
      Icons.shopping_bag_outlined,
      const Color(MyColors.pickedUp),
      () => c.markPickedUp(order.id),
    );
  }
  return (
    order.status == OrderStatus.pending
        ? 'Waiting for restaurant to accept'
        : 'Waiting for restaurant',
    Icons.hourglass_top_rounded,
    const Color(MyColors.textMute),
    null,
  );
}

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<OrdersController>();
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: DefaultTabController(
        length: 3,
        child: Scaffold(
          backgroundColor: const Color(MyColors.scaffold),
          body: NestedScrollView(
            headerSliverBuilder: (context, innerBoxIsScrolled) => [
              SliverToBoxAdapter(
                child: _DashboardHeader(
                  controller: controller,
                  onLogout: () => _confirmLogout(context),
                ),
              ),
              SliverPersistentHeader(
                pinned: true,
                delegate: _TabBarDelegate(controller: controller),
              ),
            ],
            body: const TabBarView(
              children: [
                _OrdersList(kind: _OrdersKind.incoming),
                _OrdersList(kind: _OrdersKind.active),
                _OrdersList(kind: _OrdersKind.history),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _confirmLogout(BuildContext context) {
    Get.dialog(
      AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20.r),
        ),
        title: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 52.w,
              height: 52.w,
              decoration: BoxDecoration(
                color: const Color(MyColors.error).withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: const Icon(
                Icons.logout_rounded,
                color: Color(MyColors.error),
                size: 24,
              ),
            ),
            SizedBox(height: 14.h),
            const Text('Log out'),
          ],
        ),
        content: const Text(
          'Are you sure you want to log out of your account?',
          textAlign: TextAlign.center,
        ),
        actionsAlignment: MainAxisAlignment.spaceEvenly,
        actions: [
          TextButton(onPressed: Get.back, child: const Text('Cancel')),
          TextButton(
            onPressed: () {
              Get.back();
              Get.find<OrdersController>().logout();
            },
            child: const Text(
              'Log out',
              style: TextStyle(
                color: Color(MyColors.error),
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Sticky tab bar ───────────────────────────────────────────────────────────
class _TabBarDelegate extends SliverPersistentHeaderDelegate {
  final OrdersController controller;
  _TabBarDelegate({required this.controller});

  @override
  double get minExtent => 48.h;
  @override
  double get maxExtent => 48.h;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return SizedBox.expand(
      child: ColoredBox(
        color: const Color(MyColors.scaffold),
        child: TabBar(
          labelColor: const Color(MyColors.primaryText),
          unselectedLabelColor: const Color(MyColors.textMute),
          indicatorColor: const Color(MyColors.primary),
          indicatorWeight: 3,
          labelStyle: TextStyle(fontSize: 13.sp, fontWeight: FontWeight.w700),
          unselectedLabelStyle: TextStyle(
            fontSize: 13.sp,
            fontWeight: FontWeight.w500,
          ),
          tabs: [
            Obx(
              () => Tab(
                text:
                    'New (${controller.offers.length + controller.incoming.length})',
              ),
            ),
            Obx(() => Tab(text: 'Active (${controller.active.length})')),
            const Tab(text: 'History'),
          ],
        ),
      ),
    );
  }

  @override
  bool shouldRebuild(covariant _TabBarDelegate oldDelegate) => false;
}

// ── Header ───────────────────────────────────────────────────────────────────
class _DashboardHeader extends StatelessWidget {
  final OrdersController controller;
  final VoidCallback onLogout;
  const _DashboardHeader({required this.controller, required this.onLogout});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(
        20.w,
        MediaQuery.of(context).padding.top + 14.h,
        20.w,
        22.h,
      ),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [
            Color(MyColors.primaryLight),
            Color(MyColors.primary),
            Color(MyColors.primaryDeep),
          ],
        ),
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(30.r),
          bottomRight: Radius.circular(30.r),
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(MyColors.primary).withValues(alpha: 0.28),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              HungeriLogo(height: 30.h, onPrimary: true),
              const Spacer(),
              _GlassIconButton(
                icon: Icons.person_outline_rounded,
                tooltip: 'Profile',
                onTap: () => Get.toNamed(AppRoutes.profile),
              ),
              SizedBox(width: 10.w),
              _GlassIconButton(
                icon: Icons.logout_rounded,
                tooltip: 'Log out',
                onTap: onLogout,
              ),
            ],
          ),
          SizedBox(height: 16.h),
          Obx(() {
            final user = SessionService.instance.user.value;
            final name = user?.firstName.isNotEmpty == true
                ? user!.firstName
                : (user?.name.isNotEmpty == true ? user!.name : 'Rider');

            return Row(
              children: [
                GestureDetector(
                  onTap: () => Get.toNamed(AppRoutes.profile),
                  child: UserAvatar(
                    name: name,
                    url: user?.avatarUrl,
                    size: 48.w,
                    background: Colors.white.withValues(alpha: 0.18),
                  ),
                ),
                SizedBox(width: 12.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${_greetingWord()}, $name',
                        style: TextStyle(
                          fontSize: 17.sp,
                          fontWeight: FontWeight.w700,
                          color: const Color(MyColors.onPrimary),
                          letterSpacing: -0.2,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      SizedBox(height: 3.h),
                      Text(
                        DateFormat('EEE, d MMM').format(DateTime.now()),
                        style: TextStyle(
                          fontSize: 12.sp,
                          color: const Color(
                            MyColors.onPrimary,
                          ).withValues(alpha: 0.92),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            );
          }),
          SizedBox(height: 18.h),
          Obx(
            () => controller.isApproved
                ? _OnlineToggleCard(controller: controller)
                : _ApprovalCard(controller: controller),
          ),
          LocationBanner(controller: controller),
          SizedBox(height: 14.h),
          Obx(
            () => GestureDetector(
              // Earnings wait for approval, like the rest of the work.
              onTap: controller.isApproved
                  ? () => Get.toNamed(AppRoutes.earnings)
                  : null,
              child: _StatsRow(
                deliveries: controller.deliveriesToday.value,
                earnings: controller.earnedToday.value,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GlassIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  const _GlassIconButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.white.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(14.r),
        child: InkWell(
          borderRadius: BorderRadius.circular(14.r),
          onTap: onTap,
          child: SizedBox(
            width: 42.w,
            height: 42.w,
            child: Icon(
              icon,
              color: const Color(MyColors.onPrimary),
              size: 19.sp,
            ),
          ),
        ),
      ),
    );
  }
}

// ── Online / offline toggle ──────────────────────────────────────────────────
class _OnlineToggleCard extends StatelessWidget {
  final OrdersController controller;
  const _OnlineToggleCard({required this.controller});

  /// Going online starts sharing the location, so explain and ask first. The
  /// rider can still work without it; the banner keeps offering to turn it on.
  Future<void> _toggle() async {
    if (!controller.isOnline.value &&
        await LocationService.instance.needsPermission &&
        await explainLocation()) {
      await LocationService.instance.requestPermission();
    }
    await controller.toggleOnline();
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final isOnline = controller.isOnline.value;
      return Container(
        padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.h),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(18.r),
          border: Border.all(color: Colors.white.withValues(alpha: 0.24)),
        ),
        child: Row(
          children: [
            isOnline
                ? const _BreathingDot()
                : Container(
                    width: 10.w,
                    height: 10.w,
                    decoration: const BoxDecoration(
                      color: Color(MyColors.onPrimary),
                      shape: BoxShape.circle,
                    ),
                  ),
            SizedBox(width: 10.w),
            Expanded(
              child: Text(
                isOnline
                    ? "You're online — new orders show up below"
                    : "You're offline — go online to get new orders",
                style: TextStyle(
                  fontSize: 12.5.sp,
                  fontWeight: FontWeight.w600,
                  color: const Color(MyColors.onPrimary),
                ),
              ),
            ),
            Switch(
              value: isOnline,
              onChanged: controller.isTogglingOnline.value
                  ? null
                  : (_) => _toggle(),
              activeThumbColor: Colors.white,
              activeTrackColor: const Color(MyColors.online),
              inactiveThumbColor: Colors.white,
              inactiveTrackColor: Colors.white.withValues(alpha: 0.3),
            ),
          ],
        ),
      );
    });
  }
}

/// Shown instead of the shift switch until staff approve the rider.
class _ApprovalCard extends StatelessWidget {
  final OrdersController controller;
  const _ApprovalCard({required this.controller});

  @override
  Widget build(BuildContext context) {
    final status = controller.approvalStatus.value ?? 'pending';
    final rejected = status == 'rejected';
    final message = controller.gateMessage.value.isNotEmpty
        ? controller.gateMessage.value
        : rejected
        ? 'Your application was not approved. Contact Hungeri.'
        : "Hungeri staff are reviewing your documents. We'll notify you once you're approved.";
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.h),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.28),
        borderRadius: BorderRadius.circular(18.r),
        border: Border.all(color: Colors.white.withValues(alpha: 0.4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            rejected ? Icons.block_rounded : Icons.hourglass_top_rounded,
            color: const Color(MyColors.onPrimary),
            size: 20.sp,
          ),
          SizedBox(width: 10.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  controller.approvalLabel.value.isNotEmpty
                      ? controller.approvalLabel.value
                      : rejected
                      ? 'Not approved'
                      : 'Waiting for approval',
                  style: TextStyle(
                    fontSize: 13.sp,
                    fontWeight: FontWeight.w700,
                    color: const Color(MyColors.onPrimary),
                  ),
                ),
                SizedBox(height: 3.h),
                Text(
                  message,
                  style: TextStyle(
                    fontSize: 12.sp,
                    color: const Color(MyColors.onPrimary),
                    height: 1.35,
                  ),
                ),
                if (controller.rider.value?.canEdit == true) ...[
                  SizedBox(height: 10.h),
                  ElevatedButton(
                    onPressed: () => Get.toNamed(AppRoutes.signup),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(MyColors.onPrimary),
                      foregroundColor: Colors.white,
                      padding: EdgeInsets.symmetric(
                        horizontal: 18.w,
                        vertical: 10.h,
                      ),
                    ),
                    child: Text(
                      rejected ? 'Fix and send again' : 'Finish sign-up',
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BreathingDot extends StatefulWidget {
  const _BreathingDot();

  @override
  State<_BreathingDot> createState() => _BreathingDotState();
}

class _BreathingDotState extends State<_BreathingDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, child) {
        final t = Curves.easeInOut.transform(_ctrl.value);
        return Container(
          width: 10.w,
          height: 10.w,
          decoration: BoxDecoration(
            color: const Color(MyColors.online),
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: const Color(
                  MyColors.online,
                ).withValues(alpha: 0.35 + t * 0.4),
                blurRadius: 4 + t * 8,
                spreadRadius: t * 2,
              ),
            ],
          ),
        );
      },
    );
  }
}

// ── Stats row ─────────────────────────────────────────────────────────────────
class _StatsRow extends StatelessWidget {
  final int deliveries;
  final num earnings;
  const _StatsRow({required this.deliveries, required this.earnings});

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _StatTile(
              value: deliveries.toDouble(),
              format: (v) => v.toStringAsFixed(0),
              label: 'Deliveries today',
              icon: Icons.local_shipping_rounded,
            ),
          ),
          SizedBox(width: 12.w),
          Expanded(
            child: _StatTile(
              value: earnings.toDouble(),
              format: (v) => formatMoneyAnimated(v, earnings.toDouble()),
              label: "Today's earnings ›",
              icon: Icons.account_balance_wallet_rounded,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  final double value;
  final String Function(double) format;
  final String label;
  final IconData icon;

  const _StatTile({
    required this.value,
    required this.format,
    required this.label,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(14.r),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.28),
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: Colors.white.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            icon,
            color: const Color(MyColors.onPrimary).withValues(alpha: 0.9),
            size: 16.sp,
          ),
          SizedBox(height: 10.h),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: value),
            duration: const Duration(milliseconds: 800),
            curve: Curves.easeOutCubic,
            builder: (_, v, __) => Text(
              format(v),
              style: TextStyle(
                fontSize: 18.sp,
                fontWeight: FontWeight.w800,
                color: const Color(MyColors.onPrimary),
                letterSpacing: -0.3,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          SizedBox(height: 3.h),
          Text(
            label,
            style: TextStyle(
              fontSize: 11.sp,
              color: const Color(MyColors.onPrimary).withValues(alpha: 0.88),
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

// ── Orders list ───────────────────────────────────────────────────────────────
class _OrdersList extends StatelessWidget {
  final _OrdersKind kind;
  const _OrdersList({required this.kind});

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<OrdersController>();
    return RefreshIndicator(
      color: const Color(MyColors.primary),
      onRefresh: controller.refreshOrders,
      child: Obx(() {
        // Each entry is a delivery, plus the offer id when it's an open offer.
        final List<(OrderModel, OfferModel?)> list = switch (kind) {
          _OrdersKind.incoming => [
            for (final o in controller.offers) (o.order, o),
            for (final d in controller.incoming) (d, null),
          ],
          _OrdersKind.active => [for (final d in controller.active) (d, null)],
          _OrdersKind.history => [
            for (final d in controller.history) (d, null),
          ],
        };

        if (list.isEmpty && controller.isLoading.value) {
          return const Center(
            child: CircularProgressIndicator(color: Color(MyColors.primary)),
          );
        }

        if (list.isEmpty) {
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.only(bottom: 24.h),
            children: [
              SizedBox(
                height: MediaQuery.of(context).size.height * 0.6,
                child: _EmptyOrders(
                  kind: kind,
                  isOnline: controller.isOnline.value,
                  isApproved: controller.isApproved,
                  whyEmpty: controller.offersMessage.value,
                ),
              ),
            ],
          );
        }

        final more =
            kind == _OrdersKind.history && controller.historyPage.value.hasMore;

        return ListView.separated(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(16.w, 14.h, 16.w, 24.h),
          itemCount: list.length + (more ? 1 : 0),
          separatorBuilder: (_, __) => SizedBox(height: 12.h),
          itemBuilder: (_, i) {
            if (i == list.length) {
              return Obx(
                () => TextButton(
                  onPressed: controller.loadingMoreHistory.value
                      ? null
                      : controller.loadMoreHistory,
                  child: Text(
                    controller.loadingMoreHistory.value
                        ? 'Loading…'
                        : 'Show older orders',
                  ),
                ),
              );
            }
            final (order, offer) = list[i];
            final key = offer != null ? 'offer-${offer.id}' : order.id;
            return _StaggeredEntry(
              key: ValueKey(key),
              index: i,
              child: _OrderCard(
                key: ValueKey('$key-${order.awaitingResponse}'),
                order: order,
                offer: offer,
                kind: kind,
              ),
            );
          },
        );
      }),
    );
  }
}

// ── Staggered fade + slide-in entrance ──────────────────────────────────────
class _StaggeredEntry extends StatefulWidget {
  final int index;
  final Widget child;
  const _StaggeredEntry({super.key, required this.index, required this.child});

  @override
  State<_StaggeredEntry> createState() => _StaggeredEntryState();
}

class _StaggeredEntryState extends State<_StaggeredEntry>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 380),
  );
  late final Animation<double> _fade = CurvedAnimation(
    parent: _ctrl,
    curve: Curves.easeOutCubic,
  );
  late final Animation<Offset> _slide = Tween<Offset>(
    begin: const Offset(0, 0.06),
    end: Offset.zero,
  ).animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeOutCubic));

  @override
  void initState() {
    super.initState();
    Future.delayed(Duration(milliseconds: 45 * widget.index.clamp(0, 8)), () {
      if (mounted) _ctrl.forward();
    });
  }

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

class _OrderCard extends StatefulWidget {
  final OrderModel order;

  /// Set when this is an open offer (GET /rider/offers) rather than a
  /// delivery the rider already holds.
  final OfferModel? offer;
  final _OrdersKind kind;
  const _OrderCard({
    super.key,
    required this.order,
    this.offer,
    required this.kind,
  });

  @override
  State<_OrderCard> createState() => _OrderCardState();
}

class _OrderCardState extends State<_OrderCard>
    with SingleTickerProviderStateMixin {
  AnimationController? _pulseCtrl;

  bool get _isOffer => widget.offer != null;

  bool get _isUrgent =>
      widget.kind == _OrdersKind.incoming &&
      (_isOffer || widget.order.awaitingResponse);

  @override
  void initState() {
    super.initState();
    if (_isUrgent) {
      _pulseCtrl = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 1400),
      )..repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _pulseCtrl?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final order = widget.order;
    final kind = widget.kind;
    final controller = Get.find<OrdersController>();
    // Offers carry only item_count; deliveries carry the items.
    final itemsSummary = order.items.isNotEmpty
        ? order.items.map((i) => '${i.qty}x ${i.name}').join(', ')
        : order.itemCount > 0
        ? '${order.itemCount} item${order.itemCount == 1 ? '' : 's'}'
        : '';
    final offer = widget.offer;
    final distances = [
      if (offer?.toPickupKm != null) '${_km(offer!.toPickupKm!)} to pickup',
      if (offer?.deliveryKm != null) '${_km(offer!.deliveryKm!)} delivery',
    ].join(' • ');
    final timeRef = order.deliveredAt ?? order.cancelledAt ?? order.assignedAt;

    final card = Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(16.r),
        // An offer isn't ours until accepted, so it has no detail screen.
        onTap: _isOffer
            ? null
            : () => Get.toNamed(AppRoutes.orderDetail, arguments: order.id),
        child: Container(
          padding: EdgeInsets.all(14.r),
          decoration: BoxDecoration(
            color: const Color(MyColors.surface),
            borderRadius: BorderRadius.circular(16.r),
            border: Border.all(
              color: _isUrgent
                  ? const Color(MyColors.incoming).withValues(alpha: 0.45)
                  : const Color(MyColors.border),
              width: _isUrgent ? 1.4 : 1,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.03),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _RestaurantAvatar(name: order.restaurantName),
                  SizedBox(width: 10.w),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('#${order.code}', style: AppText.bodyMid),
                        SizedBox(height: 2.h),
                        Text(
                          order.restaurantName,
                          style: AppText.small.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  SizedBox(width: 8.w),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      _isOffer ? const _OfferChip() : _StatusChip(order: order),
                      // Usually not confirmed yet; the rider need not wait for it.
                      if (_isOffer) ...[
                        SizedBox(height: 5.h),
                        Text(orderStatusUi(order).chip, style: AppText.caption),
                      ] else if (timeRef != null) ...[
                        SizedBox(height: 5.h),
                        Text(_timeAgo(timeRef), style: AppText.caption),
                      ],
                    ],
                  ),
                ],
              ),
              if (order.scheduledFor != null) ...[
                SizedBox(height: 10.h),
                _ScheduledBanner(at: order.scheduledFor!),
              ],
              SizedBox(height: 10.h),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.location_on_outlined,
                    size: 14.sp,
                    color: const Color(MyColors.textMute),
                  ),
                  SizedBox(width: 6.w),
                  Expanded(
                    child: Text(
                      order.deliveryAddress,
                      style: AppText.small,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              if (distances.isNotEmpty) ...[
                SizedBox(height: 6.h),
                Row(
                  children: [
                    Icon(
                      Icons.route_outlined,
                      size: 14.sp,
                      color: const Color(MyColors.textMute),
                    ),
                    SizedBox(width: 6.w),
                    Text(distances, style: AppText.caption),
                  ],
                ),
              ],
              if (itemsSummary.isNotEmpty) ...[
                SizedBox(height: 10.h),
                Text(
                  itemsSummary,
                  style: AppText.caption,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
              SizedBox(height: 10.h),
              Container(height: 1, color: const Color(MyColors.border)),
              SizedBox(height: 10.h),
              Row(
                children: [
                  if (order.isCashToCollect) ...[
                    Icon(
                      Icons.payments_outlined,
                      size: 14.sp,
                      color: const Color(MyColors.warning),
                    ),
                    SizedBox(width: 4.w),
                    Text(
                      'Collect ${formatMoney(order.cashToCollect)}',
                      style: AppText.caption.copyWith(
                        fontWeight: FontWeight.w700,
                        color: const Color(MyColors.warning),
                      ),
                    ),
                  ] else
                    Text(order.paymentLabel, style: AppText.caption),
                  const Spacer(),
                  Text('You earn', style: AppText.caption),
                  SizedBox(width: 4.w),
                  Text(formatMoney(order.riderFee), style: AppText.price),
                ],
              ),
              if (kind == _OrdersKind.incoming) ...[
                SizedBox(height: 12.h),
                Obx(() {
                  final offerId = widget.offer?.id;
                  // Offers: Skip / Accept (off while meta.can_take is false).
                  // Held deliveries: driven by `can`.
                  final busy = controller.busy.contains(offerId ?? order.id);
                  // Dimmed, but a tap still says why (acceptOffer explains).
                  final blocked =
                      offerId != null && !controller.canTakeOffers.value;
                  final showSecondary = offerId != null || order.can.decline;
                  final showAccept = offerId != null || order.can.accept;
                  final secondaryColor = offerId != null
                      ? const Color(MyColors.textMute)
                      : const Color(MyColors.error);
                  return Row(
                    children: [
                      if (showSecondary) ...[
                        Expanded(
                          child: OutlinedButton(
                            onPressed: busy
                                ? null
                                : offerId != null
                                ? () => controller.skipOffer(offerId)
                                : () => confirmHandBack(order),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: secondaryColor,
                              side: BorderSide(color: secondaryColor),
                              padding: EdgeInsets.symmetric(vertical: 11.h),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12.r),
                              ),
                            ),
                            child: Text(offerId != null ? 'Skip' : 'Hand back'),
                          ),
                        ),
                        SizedBox(width: 10.w),
                      ],
                      if (showAccept)
                        Expanded(
                          child: _BouncyButton(
                            onTap: busy
                                ? () {}
                                : offerId != null
                                ? () => controller.acceptOffer(offerId)
                                : () => controller.acceptOrder(order.id),
                            child: Container(
                              alignment: Alignment.center,
                              padding: EdgeInsets.symmetric(vertical: 11.h),
                              decoration: BoxDecoration(
                                color: const Color(
                                  MyColors.primary,
                                ).withValues(alpha: busy || blocked ? 0.45 : 1),
                                borderRadius: BorderRadius.circular(12.r),
                              ),
                              child: busy
                                  ? SizedBox(
                                      width: 18.w,
                                      height: 18.w,
                                      child: const CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Color(MyColors.onPrimary),
                                      ),
                                    )
                                  : const Text(
                                      'Accept',
                                      style: TextStyle(
                                        color: Color(MyColors.onPrimary),
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                            ),
                          ),
                        ),
                    ],
                  );
                }),
              ],
              if (kind == _OrdersKind.active) ...[
                SizedBox(height: 12.h),
                Obx(() {
                  final busy = controller.busy.contains(order.id);
                  final (label, icon, color, action) = _nextStep(
                    order,
                    controller,
                  );
                  final button = SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: busy || action == null ? null : action,
                      icon: busy
                          ? SizedBox(
                              width: 16.w,
                              height: 16.w,
                              child: const CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Icon(icon, size: 18.sp),
                      label: Text(label),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: color,
                        foregroundColor: Colors.white,
                        disabledBackgroundColor: color.withValues(alpha: 0.15),
                        disabledForegroundColor: const Color(MyColors.textMute),
                        padding: EdgeInsets.symmetric(vertical: 11.h),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12.r),
                        ),
                      ),
                    ),
                  );
                  if (!order.can.fail) return button;
                  return Column(
                    children: [
                      button,
                      TextButton(
                        onPressed: busy
                            ? null
                            : () => showFailDeliverySheet(order),
                        style: TextButton.styleFrom(
                          foregroundColor: const Color(MyColors.error),
                        ),
                        child: const Text('Could not deliver'),
                      ),
                    ],
                  );
                }),
              ],
            ],
          ),
        ),
      ),
    );

    if (_pulseCtrl == null) return card;

    return AnimatedBuilder(
      animation: _pulseCtrl!,
      builder: (context, child) {
        final t = Curves.easeInOut.transform(_pulseCtrl!.value);
        return Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16.r),
            boxShadow: [
              BoxShadow(
                color: const Color(
                  MyColors.incoming,
                ).withValues(alpha: 0.10 + t * 0.18),
                blurRadius: 8 + t * 12,
                spreadRadius: t * 1.5,
              ),
            ],
          ),
          child: child,
        );
      },
      child: card,
    );
  }
}

/// Shared confirm dialog for handing an order back to Hungeri.
/// Returns true if the order left the rider's list.
Future<bool> confirmHandBack(OrderModel order) async {
  final confirmed = await Get.dialog<bool>(
    AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20.r)),
      title: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 52.w,
            height: 52.w,
            decoration: BoxDecoration(
              color: const Color(MyColors.error).withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: const Icon(
              Icons.undo_rounded,
              color: Color(MyColors.error),
              size: 24,
            ),
          ),
          SizedBox(height: 14.h),
          const Text('Hand back order'),
        ],
      ),
      content: Text(
        'Hand order #${order.code} back to Hungeri? It will be offered to other riders, and you won\'t be offered it again.',
        textAlign: TextAlign.center,
      ),
      actionsAlignment: MainAxisAlignment.spaceEvenly,
      actions: [
        TextButton(
          onPressed: () => Navigator.of(Get.overlayContext!).pop(false),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.of(Get.overlayContext!).pop(true),
          child: const Text(
            'Hand back',
            style: TextStyle(
              color: Color(MyColors.error),
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    ),
  );
  if (confirmed != true) return false;
  return Get.find<OrdersController>().declineOrder(order.id);
}

class _ScheduledBanner extends StatelessWidget {
  final DateTime at;
  const _ScheduledBanner({required this.at});

  @override
  Widget build(BuildContext context) {
    const color = Color(MyColors.accepted);
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 8.h),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10.r),
      ),
      child: Row(
        children: [
          Icon(Icons.event_rounded, size: 14.sp, color: color),
          SizedBox(width: 6.w),
          Text(
            'Scheduled for ${DateFormat('EEE d MMM, h:mm a').format(at)}',
            style: TextStyle(
              fontSize: 12.sp,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

// ── Restaurant avatar graphic ────────────────────────────────────────────────
const List<List<Color>> _avatarPalettes = [
  [Color(0xFFFF9F68), Color(0xFFFF6B6B)],
  [Color(0xFF6DD5FA), Color(0xFF2980B9)],
  [Color(0xFFA18CD1), Color(0xFFFBC2EB)],
  [Color(0xFF43E97B), Color(0xFF2F9E6E)],
  [Color(MyColors.primaryDeep), Color(MyColors.primaryText)],
];

class _RestaurantAvatar extends StatelessWidget {
  final String name;
  const _RestaurantAvatar({required this.name});

  @override
  Widget build(BuildContext context) {
    final initial = name.isNotEmpty ? name[0].toUpperCase() : '?';
    final seed = name.codeUnits.fold<int>(0, (a, b) => a + b);
    final colors = _avatarPalettes[seed % _avatarPalettes.length];
    return Container(
      width: 40.w,
      height: 40.w,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ),
        borderRadius: BorderRadius.circular(12.r),
        boxShadow: [
          BoxShadow(
            color: colors.last.withValues(alpha: 0.35),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      alignment: Alignment.center,
      child: Text(
        initial,
        style: TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w700,
          fontSize: 16.sp,
        ),
      ),
    );
  }
}

// ── Tactile press animation for the Accept button ───────────────────────────
class _BouncyButton extends StatefulWidget {
  final VoidCallback onTap;
  final Widget child;
  const _BouncyButton({required this.onTap, required this.child});

  @override
  State<_BouncyButton> createState() => _BouncyButtonState();
}

class _BouncyButtonState extends State<_BouncyButton> {
  double _scale = 1;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _scale = 0.95),
      onTapUp: (_) => setState(() => _scale = 1),
      onTapCancel: () => setState(() => _scale = 1),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _scale,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

class _OfferChip extends StatelessWidget {
  const _OfferChip();

  @override
  Widget build(BuildContext context) {
    const color = Color(MyColors.incoming);
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 9.w, vertical: 4.h),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20.r),
      ),
      child: Text(
        'Offer',
        style: TextStyle(
          fontSize: 10.sp,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  final OrderModel order;
  const _StatusChip({required this.order});

  @override
  Widget build(BuildContext context) {
    final ui = orderStatusUi(order);
    final label = ui.chip;
    final color = ui.color;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 9.w, vertical: 4.h),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20.r),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10.sp,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

class _EmptyOrders extends StatelessWidget {
  final _OrdersKind kind;
  final bool isOnline;
  final bool isApproved;

  /// The server's reason there is nothing to take, if it gave one.
  final String whyEmpty;
  const _EmptyOrders({
    required this.kind,
    required this.isOnline,
    required this.isApproved,
    required this.whyEmpty,
  });

  (IconData, String, String) get _meta => switch (kind) {
    _OrdersKind.incoming when !isApproved => (
      Icons.hourglass_top_rounded,
      'No orders yet',
      "You'll get orders once Hungeri approves your documents.",
    ),
    _OrdersKind.incoming => (
      Icons.inbox_rounded,
      'No new orders',
      whyEmpty.isNotEmpty
          ? whyEmpty
          : isOnline
          ? "You're online — new orders near you show up here."
          : 'Go online from the toggle above to get new orders.',
    ),
    _OrdersKind.active => (
      Icons.two_wheeler_outlined,
      'Nothing active',
      'Orders you accept will appear here for pickup and delivery.',
    ),
    _OrdersKind.history => (
      Icons.receipt_long_rounded,
      'No history yet',
      'Delivered and cancelled orders will show up here.',
    ),
  };

  @override
  Widget build(BuildContext context) {
    final (icon, title, subtitle) = _meta;
    return Center(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 32.w),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _FloatingIcon(
              child: Container(
                width: 72.w,
                height: 72.w,
                decoration: BoxDecoration(
                  color: const Color(MyColors.primary).withValues(alpha: 0.08),
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Icon(
                  icon,
                  size: 32.sp,
                  color: const Color(MyColors.primaryText),
                ),
              ),
            ),
            SizedBox(height: 16.h),
            Text(title, style: AppText.bodyMid),
            SizedBox(height: 6.h),
            Text(subtitle, style: AppText.small, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}

// ── Gentle vertical float for the empty-state icon ──────────────────────────
class _FloatingIcon extends StatefulWidget {
  final Widget child;
  const _FloatingIcon({required this.child});

  @override
  State<_FloatingIcon> createState() => _FloatingIconState();
}

class _FloatingIconState extends State<_FloatingIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  )..repeat(reverse: true);
  late final Animation<double> _offset = Tween<double>(
    begin: -5,
    end: 5,
  ).animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut));

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _offset,
      builder: (context, child) =>
          Transform.translate(offset: Offset(0, _offset.value), child: child),
      child: widget.child,
    );
  }
}
