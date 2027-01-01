import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import '../models/earnings_model.dart';
import '../models/order_model.dart';
import '../models/rider_model.dart';
import '../models/user_model.dart';
import '../services/api_service.dart';
import '../services/location_service.dart';
import '../services/push_service.dart';
import '../services/pusher_service.dart';
import '../services/session_service.dart';
import '../utils/app_constants.dart';
import '../utils/app_routes.dart';
import '../utils/app_snackbar.dart';
import '../utils/money.dart';

class OrdersController extends GetxController {
  final _api = ApiService.instance;
  final _session = SessionService.instance;
  final _pusher = PusherService.instance;
  final _location = LocationService.instance;

  /// What the rider holds now (GET /rider/deliveries).
  final RxList<OrderModel> orders = <OrderModel>[].obs;

  /// Finished deliveries (GET /rider/deliveries/history).
  final RxList<OrderModel> finished = <OrderModel>[].obs;
  final Rx<PageInfo> historyPage = const PageInfo().obs;
  final RxBool loadingMoreHistory = false.obs;

  /// Orders this rider can take now (GET /rider/offers).
  final RxList<OfferModel> offers = <OfferModel>[].obs;

  /// GET /rider/offers meta: false while offline or already on a delivery.
  /// The list is then empty and [offersMessage] says why.
  final RxBool canTakeOffers = true.obs;
  final RxString offersMessage = ''.obs;

  /// From GET /rider/me, or a 403 from the approval gate. Null = unknown,
  /// treated as approved.
  final RxnString approvalStatus = RxnString();

  /// The work profile and signup state, from GET /rider/me.
  final Rxn<RiderModel> rider = Rxn<RiderModel>();

  /// The server's reason while the account isn't approved yet.
  final RxString gateMessage = ''.obs;

  /// The approval state in the server's words, e.g. "Documents being verified".
  final RxString approvalLabel = ''.obs;

  final RxBool isLoading = true.obs;
  final RxBool isTogglingOnline = false.obs;

  /// Delivery ids with an action in flight, so buttons can't be double-tapped.
  final RxSet<String> busy = <String>{}.obs;

  final RxInt deliveriesToday = 0.obs;
  final RxDouble earnedToday = 0.0.obs;

  String _realtimeUserId = '';
  bool _loadedOnce = false;
  bool _offersLoadedOnce = false;
  bool _loggingOut = false;
  Timer? _poll;
  AppLifecycleListener? _lifecycle;

  RxBool get isOnline => _session.isOnline;

  bool get isApproved =>
      gateMessage.value.isEmpty &&
      (approvalStatus.value == null || approvalStatus.value == 'approved');

  List<OrderModel> get incoming =>
      orders.where((o) => o.awaitingResponse).toList()
        ..sort((a, b) => a.sortTime.compareTo(b.sortTime));

  List<OrderModel> get active =>
      orders.where((o) => o.inProgress).toList()
        ..sort((a, b) => a.sortTime.compareTo(b.sortTime));

  List<OrderModel> get history {
    final seen = <String>{};
    final list = <OrderModel>[
      ...orders.where((o) => o.isFinal),
      ...finished,
    ].where((o) => seen.add(o.id)).toList();
    list.sort(
      (a, b) => (b.deliveredAt ?? b.cancelledAt ?? b.sortTime).compareTo(
        a.deliveredAt ?? a.cancelledAt ?? a.sortTime,
      ),
    );
    return list;
  }

  @override
  void onInit() {
    super.onInit();
    _pusher.onEvent = _onPusherEvent;
    PushService.instance.attachDashboard(
      refresh: refreshOrders,
      openOrder: _openOrder,
    );
    _lifecycle = AppLifecycleListener(onResume: refreshOrders);
    _poll = Timer.periodic(AppConstants.pollInterval, (_) => _loadWork());
    _bootstrap();
  }

  @override
  void onClose() {
    _poll?.cancel();
    _location.stop();
    _lifecycle?.dispose();
    _pusher.onEvent = null;
    PushService.instance.detachDashboard();
    super.onClose();
  }

  Future<void> _bootstrap() async {
    _connectRealtime(_session.userId);
    // Re-register on every launch so a rotated FCM token reaches the server.
    PushService.instance.registerDevice();
    await refreshOrders();
    isLoading.value = false;
  }

  Future<void> refreshOrders() async {
    await _loadMe();
    await Future.wait([_loadWork(), _loadHistory(), _loadEarnings()]);
  }

  /// What needs the rider's attention now: offers and assigned deliveries.
  Future<void> _loadWork() async {
    await Future.wait([_loadOffers(), _loadDeliveries()]);
    _syncLocation();
  }

  /// The location is shared while online, and for as long as an accepted order
  /// is in hand even when offline, because its customer is watching it.
  void _syncLocation() {
    if (_loggingOut) return;
    _location.sync(wanted: isOnline.value || active.isNotEmpty);
  }

  /// From the dashboard banner, after the rider read why it is needed.
  Future<void> allowLocation() async {
    await _location.requestPermission();
    _syncLocation();
  }

  OrderModel? byId(String id) {
    for (final o in orders) {
      if (o.id == id) return o;
    }
    for (final o in finished) {
      if (o.id == id) return o;
    }
    return null;
  }

  // ── Loading ────────────────────────────────────────────────────────────────
  Future<void> _loadMe() async {
    try {
      final res = await _api.get('/me');
      applyRider(res['data']);
    } catch (e) {
      _handleError(e, silent: true);
    }
  }

  /// Reads /rider/me (and the online/offline answers). Tolerates the rider
  /// fields at the top level or under `rider`, and the shift under `shift`.
  void applyRider(dynamic data) {
    // An answer that lands after signing out must not sign back in.
    if (data is! Map || _loggingOut) return;
    final json = data['rider'] is Map ? data['rider'] as Map : data;
    final shift = data['shift'] is Map ? data['shift'] as Map : json;

    _session.isOnline.value =
        (shift['is_online'] ?? json['is_online'] ?? data['is_online']) == true;

    final approval = json['approval'];
    if (approval is Map && approval['status'] != null) {
      rider.value = RiderModel.fromJson(json.cast<String, dynamic>());
      approvalStatus.value = approval['status'].toString();
      approvalLabel.value = approval['label']?.toString() ?? '';
      gateMessage.value = approval['can_work'] == true
          ? ''
          : approval['message']?.toString() ?? '';
    }

    // Fallback if the session has no user id (normally set from sign-in).
    final user = (data['user'] ?? json['user']) as Map?;
    final userId = user?['id']?.toString();
    if (userId != null) {
      _connectRealtime(userId);
      // Staff may have changed the name; the stored copy is from sign-in.
      _session.saveUser(UserModel.fromJson(user!.cast<String, dynamic>()));
    }
  }

  /// Joins private-users.{user_id}, which fires on every new inbox
  /// notification (offers, assignments, approval).
  void _connectRealtime(String userId) {
    if (userId.isEmpty || userId == _realtimeUserId) return;
    _realtimeUserId = userId;
    _pusher.connect(userId: userId);
  }

  Future<void> _loadDeliveries() async {
    try {
      final res = await _api.get('/deliveries');
      final list = (res['data'] as List)
          .map((e) => OrderModel.fromJson((e as Map).cast<String, dynamic>()))
          .toList();
      _announceNew(list);
      orders.assignAll(list);
      _passedGate();
    } catch (e) {
      _handleError(e, silent: true);
    }
  }

  Future<void> _loadOffers() async {
    try {
      final res = await _api.get('/offers');
      final list = (res['data'] as List)
          .map((e) => OfferModel.fromJson((e as Map).cast<String, dynamic>()))
          .toList();
      final meta = res['meta'];
      canTakeOffers.value = meta is Map ? meta['can_take'] != false : true;
      offersMessage.value = meta is Map
          ? (meta['message']?.toString() ?? '')
          : '';
      _announceNewOffers(list);
      offers.assignAll(list);
      _passedGate();
    } catch (e) {
      _handleError(e, silent: true);
    }
  }

  Future<void> loadMoreHistory() async {
    if (loadingMoreHistory.value || !historyPage.value.hasMore) return;
    loadingMoreHistory.value = true;
    await _loadHistory(page: historyPage.value.page + 1);
    loadingMoreHistory.value = false;
  }

  /// A refresh fetches the first page only, and keeps older ones on screen.
  Future<void> _loadHistory({int page = 1}) async {
    try {
      final res = await _api.get('/deliveries/history?per_page=20&page=$page');
      final list = (res['data'] as List)
          .map((e) => OrderModel.fromJson((e as Map).cast<String, dynamic>()))
          .toList();
      final fresh = list.map((o) => o.id).toSet();
      finished.assignAll([
        ...list,
        ...finished.where((o) => !fresh.contains(o.id)),
      ]);
      if (page > historyPage.value.page || historyPage.value.page == 1) {
        historyPage.value = PageInfo.fromJson(res['meta']);
      }
    } catch (e) {
      _handleError(e, silent: true);
    }
  }

  Future<void> _loadEarnings() async {
    try {
      final res = await _api.get('/earnings');
      final today = res['data']?['today'] as Map?;
      deliveriesToday.value = (today?['deliveries'] as num?)?.toInt() ?? 0;
      earnedToday.value = parseMoney(today?['earned']);
    } catch (e) {
      _handleError(e, silent: true);
    }
  }

  /// Fetches one delivery fresh (detail screen). Drops it if it's no longer ours.
  Future<void> loadOne(String id) async {
    try {
      final res = await _api.get('/deliveries/$id');
      _upsert(
        OrderModel.fromJson((res['data'] as Map).cast<String, dynamic>()),
      );
    } on ApiException catch (e) {
      if (e.statusCode == 404) {
        orders.removeWhere((o) => o.id == id);
      } else {
        _handleError(e, silent: true);
      }
    } catch (e) {
      _handleError(e, silent: true);
    }
  }

  void _upsert(OrderModel order) {
    final i = orders.indexWhere((o) => o.id == order.id);
    if (i != -1) {
      orders[i] = order;
    } else if (!order.isFinal) {
      orders.add(order);
    }
    final h = finished.indexWhere((o) => o.id == order.id);
    if (h != -1) {
      finished[h] = order;
    } else if (order.isFinal) {
      finished.insert(0, order);
    }
  }

  // ── Real-time ──────────────────────────────────────────────────────────────
  /// Any inbox notification (offer, assignment, approval, cancellation) means
  /// something changed; the server is the source of truth, so re-fetch.
  void _onPusherEvent(String eventName, Map<String, dynamic> data) {
    refreshOrders();
  }

  /// Rings once for each delivery that shows up awaiting a response.
  void _announceNew(List<OrderModel> fresh) {
    final known = orders.map((o) => o.id).toSet();
    final arrivals = fresh
        .where((o) => o.awaitingResponse && !known.contains(o.id))
        .toList();
    if (!_loadedOnce) {
      _loadedOnce = true;
      return;
    }
    if (arrivals.isEmpty) return;
    final first = arrivals.first;
    _ring(
      'delivery_assigned',
      first.id,
      'New delivery ${first.code}',
      'Pick up from ${first.restaurantName}. Tap to accept.',
    );
  }

  /// Rings once for each new offer. Offers aren't ours yet, so no detail screen.
  void _announceNewOffers(List<OfferModel> fresh) {
    final known = offers.map((o) => o.id).toSet();
    final arrivals = fresh.where((o) => !known.contains(o.id)).toList();
    if (!_offersLoadedOnce) {
      _offersLoadedOnce = true;
      return;
    }
    if (arrivals.isEmpty) return;
    final first = arrivals.first.order;
    _ring(
      'delivery_offer',
      first.id,
      'New order ${first.code}',
      'From ${first.restaurantName}. First rider to accept gets it.',
    );
  }

  /// Heads-up notification with sound; once even if FCM also delivered it.
  void _ring(String type, String orderId, String title, String body) {
    HapticFeedback.heavyImpact();
    PushService.instance.alertOrder(
      type: type,
      orderId: orderId,
      title: title,
      body: body,
    );
  }

  /// A tapped notification: open the delivery if it's ours (offers aren't,
  /// so they stay on the dashboard's New tab).
  void _openOrder(String orderId) {
    Get.until((route) => route.settings.name == AppRoutes.dashboard);
    if (byId(orderId) == null) return;
    Get.toNamed(AppRoutes.orderDetail, arguments: orderId);
  }

  // ── Shift ──────────────────────────────────────────────────────────────────
  Future<void> toggleOnline() async {
    if (isTogglingOnline.value) return;
    isTogglingOnline.value = true;
    try {
      final path = isOnline.value ? '/offline' : '/online';
      final res = await _api.post(path, {});
      applyRider(res['data']);
      // Offers depend on being online, so don't wait for the next refresh.
      await _loadWork();
    } catch (e) {
      _handleError(e);
    } finally {
      isTogglingOnline.value = false;
    }
  }

  // ── Offers ─────────────────────────────────────────────────────────────────
  Future<void> acceptOffer(String offerId) async {
    if (busy.contains(offerId)) return;
    if (!canTakeOffers.value) {
      AppSnack.info(
        'Finish your current delivery',
        offersMessage.value.isNotEmpty
            ? offersMessage.value
            : 'Finish your current delivery to take another.',
      );
      return;
    }
    busy.add(offerId);
    try {
      final res = await _api.post('/offers/$offerId/accept', {});
      offers.removeWhere((o) => o.id == offerId);
      AppSnack.success(
        'Order is yours',
        res['message']?.toString() ?? 'Head to the restaurant.',
      );
      await _loadWork();
    } on ApiException catch (e) {
      if (e is UnauthorizedException || e.statusCode == 403) {
        _handleError(e);
        await _loadOffers();
      } else if (e is NoInternetException || e.statusCode == 0) {
        _handleError(e);
      } else {
        // The server says which it was: another rider was first, the order was
        // cancelled, or this rider is offline or already on a delivery.
        AppSnack.error("Can't take this order", e.message);
        await _loadOffers();
      }
    } catch (e) {
      _handleError(e);
    } finally {
      busy.remove(offerId);
    }
  }

  Future<void> skipOffer(String offerId) async {
    if (busy.contains(offerId)) return;
    busy.add(offerId);
    try {
      await _api.post('/offers/$offerId/skip', {});
    } catch (e) {
      _handleError(e, silent: true);
    } finally {
      offers.removeWhere((o) => o.id == offerId);
      busy.remove(offerId);
    }
  }

  // ── Delivery actions ───────────────────────────────────────────────────────
  Future<void> acceptOrder(String id) async {
    final ok = await _act(id, 'accept');
    if (ok) AppSnack.success('Delivery accepted', 'Head to the restaurant.');
  }

  /// Hands the order back to Hungeri. Returns true if it left the rider's list.
  Future<bool> declineOrder(String id) async {
    if (busy.contains(id)) return false;
    busy.add(id);
    try {
      final res = await _api.post('/deliveries/$id/decline', {});
      orders.removeWhere((o) => o.id == id);
      AppSnack.info('Handed back', res['message'] ?? 'Order handed back.');
      return true;
    } catch (e) {
      _handleError(e);
      await _loadDeliveries();
      return false;
    } finally {
      busy.remove(id);
    }
  }

  Future<void> markPickedUp(String id) async {
    final ok = await _act(id, 'picked-up');
    if (ok) AppSnack.success('Picked up', 'On the way to the customer.');
  }

  Future<void> markDelivered(String id) async {
    final ok = await _act(id, 'delivered');
    if (ok) {
      AppSnack.success('Delivered', 'Nice work! Fee added to your earnings.');
      _loadHistory();
      _loadEarnings();
    }
  }

  /// At the door but not handed over. Closes the order with no cash to collect.
  Future<bool> reportFailed(String id, FailReason reason, String note) async {
    final ok = await _act(id, 'failed', {
      'reason': reason.api,
      'note': note.trim().isEmpty ? null : note.trim(),
    });
    if (ok) {
      final fee = byId(id)?.riderFee ?? 0;
      AppSnack.info(
        'Marked as not delivered',
        fee > 0
            ? 'Do not collect any cash. You still earn ${formatMoney(fee)}.'
            : 'Do not collect any cash.',
      );
      _loadWork();
      _loadEarnings();
    }
    return ok;
  }

  Future<bool> _act(
    String id,
    String action, [
    Map<String, dynamic> body = const {},
  ]) async {
    if (busy.contains(id)) return false;
    busy.add(id);
    try {
      final res = await _api.post('/deliveries/$id/$action', body);
      _upsert(
        OrderModel.fromJson((res['data'] as Map).cast<String, dynamic>()),
      );
      _syncLocation();
      return true;
    } on ApiException catch (e) {
      // A retried "picked up" after a network drop means it already worked.
      if (e.message.contains('already picked')) {
        await loadOne(id);
        return true;
      }
      _handleError(e);
      if (e.statusCode == 404 || e.message.contains('no longer assigned')) {
        orders.removeWhere((o) => o.id == id);
      } else {
        await loadOne(id);
      }
      return false;
    } catch (e) {
      _handleError(e);
      return false;
    } finally {
      busy.remove(id);
    }
  }

  /// A working (section 6) endpoint answered, so the rider is approved.
  void _passedGate() {
    approvalStatus.value = 'approved';
    gateMessage.value = '';
  }

  // ── Errors & sign-out ──────────────────────────────────────────────────────
  void _handleError(Object e, {bool silent = false}) {
    if (e is UnauthorizedException) {
      sessionEnded();
      return;
    }
    // Approval gate: working endpoints answer 403 until staff approve.
    if (e is ApiException && e.statusCode == 403) {
      final data = e.body is Map ? (e.body as Map)['data'] : null;
      final status = data is Map ? data['approval_status']?.toString() : null;
      if (status != null) {
        approvalStatus.value = status;
        gateMessage.value = e.message;
        return;
      }
      // Any other 403 is the account itself: staff blocked it.
      if (_loggingOut) return;
      logout(remote: false);
      AppSnack.error(
        'Signed out',
        'Your rider account is not active. Contact Hungeri.',
      );
      return;
    }
    if (silent) return;
    final msg = e is ApiException ? e.message : 'Something went wrong.';
    AppSnack.error('Something went wrong', msg);
  }

  /// The server no longer accepts this sign-in.
  void sessionEnded() {
    if (_loggingOut) return;
    logout(remote: false);
    AppSnack.error('Signed out', 'Your session ended. Please sign in again.');
  }

  Future<void> logout({bool remote = true}) async {
    if (_loggingOut) return;
    _loggingOut = true;
    _poll?.cancel();
    await _location.stop();
    if (remote) {
      await PushService.instance.unregisterDevice();
      try {
        await _api.post('/auth/logout', {});
      } catch (_) {}
    }
    await _pusher.disconnect();
    await _session.clear();
    // Leaving the dashboard route disposes this controller.
    Get.offAllNamed(AppRoutes.login);
  }
}
