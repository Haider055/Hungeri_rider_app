import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../firebase_options.dart';
import 'alert_log.dart';
import 'api_service.dart';
import '../utils/app_snackbar.dart';

/// Shared by the app and the background isolate.
const _channel = AndroidNotificationChannel(
  'orders',
  'Orders',
  description: 'New offers, assigned deliveries and order updates',
  importance: Importance.max,
);

/// Runs in a separate isolate while the app is in the background or closed.
/// Android already shows messages that carry a `notification` block; this
/// only covers data-only messages, which would otherwise never appear.
@pragma('vm:entry-point')
Future<void> _onBackgroundMessage(RemoteMessage m) async {
  if (m.notification != null) return;
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  final local = FlutterLocalNotificationsPlugin();
  await local.initialize(
    settings: const InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(),
    ),
  );
  await PushService._show(
    local,
    title: m.data['title']?.toString() ?? 'Hungeri',
    body: m.data['body']?.toString() ?? 'You have a new delivery update.',
    data: m.data,
  );
}

/// FCM for the rider app: registers the handset (POST/DELETE /devices),
/// shows pushes while the app is open (Android never does that itself), and
/// routes notification taps.
class PushService {
  PushService._();
  static final PushService instance = PushService._();

  final _local = FlutterLocalNotificationsPlugin();
  bool _ready = false;
  String? _registeredToken;
  StreamSubscription<String>? _refreshSub;

  /// So FCM and polling only ring once for the same news.
  final AlertLog _alerts = AlertLog();

  /// Set by the dashboard: refresh deliveries, and open one by order id.
  Future<void> Function()? onRefresh;
  void Function(String orderId)? onOpenOrder;

  /// A tap that launched the app before the dashboard was ready.
  Map<String, dynamic>? _pendingTap;

  /// Call once from main(), before runApp.
  Future<void> init() async {
    await _initLocal();
    try {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
      _ready = true;
    } catch (e) {
      debugPrint('[Push] Firebase init failed, push disabled: $e');
      return;
    }
    FirebaseMessaging.onBackgroundMessage(_onBackgroundMessage);
    FirebaseMessaging.onMessage.listen(_onForegroundMessage);
    FirebaseMessaging.onMessageOpenedApp.listen((m) => _openFromTap(m.data));
    final initial = await FirebaseMessaging.instance.getInitialMessage();
    if (initial != null) _pendingTap = initial.data;
  }

  Future<void> _initLocal() async {
    try {
      await _local.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
        ),
        onDidReceiveNotificationResponse: (r) {
          final payload = r.payload;
          if (payload == null || payload.isEmpty) return;
          _openFromTap((jsonDecode(payload) as Map).cast<String, dynamic>());
        },
      );
      await _local
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.createNotificationChannel(_channel);
      final launch = await _local.getNotificationAppLaunchDetails();
      final payload = launch?.notificationResponse?.payload;
      if (launch?.didNotificationLaunchApp == true &&
          payload != null &&
          payload.isNotEmpty) {
        _pendingTap = (jsonDecode(payload) as Map).cast<String, dynamic>();
      }
    } catch (e) {
      debugPrint('[Push] local notifications unavailable: $e');
    }
  }

  // ── Device registration ─────────────────────────────────────────────────

  /// Asks for notification permission (Android 13+, iOS) and returns the
  /// FCM token, or null if unavailable.
  Future<String?> getToken() async {
    if (!_ready) return null;
    try {
      final messaging = FirebaseMessaging.instance;
      final settings = await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      debugPrint('[Push] permission: ${settings.authorizationStatus}');
      // We show our own alert in the foreground; avoid a double banner on iOS.
      await messaging.setForegroundNotificationPresentationOptions(
        alert: false,
        badge: true,
        sound: false,
      );
      return await messaging.getToken().timeout(const Duration(seconds: 8));
    } catch (e) {
      debugPrint('[Push] getToken failed: $e');
      return null;
    }
  }

  /// Call once signed in. Re-registers whenever FCM rotates the token.
  Future<void> registerDevice() async {
    final token = await getToken();
    if (token == null) {
      debugPrint('[Push] no FCM token, device not registered');
      return;
    }
    await _register(token);
    _refreshSub ??= FirebaseMessaging.instance.onTokenRefresh.listen(_register);
  }

  /// Call on sign-out, while the auth token is still valid.
  Future<void> unregisterDevice() async {
    await _refreshSub?.cancel();
    _refreshSub = null;
    final token = _registeredToken;
    if (token == null) return;
    try {
      await ApiService.instance.delete('/devices', {'token': token});
    } catch (e) {
      debugPrint('[Push] unregister failed: $e');
    }
    _registeredToken = null;
  }

  Future<void> _register(String token) async {
    try {
      // The route tags this as the rider app, so no `app` field.
      await ApiService.instance.post('/devices', {
        'token': token,
        'platform': Platform.isIOS ? 'ios' : 'android',
      });
      _registeredToken = token;
      // Paste this into Firebase console → Messaging → "Send test message"
      // to check delivery to this phone independently of the backend.
      debugPrint('[Push] registered FCM token: $token');
    } catch (e) {
      debugPrint('[Push] register failed: $e');
    }
  }

  // ── Showing alerts ──────────────────────────────────────────────────────

  void _onForegroundMessage(RemoteMessage m) {
    debugPrint('[Push] foreground message: ${m.data} ${m.notification?.title}');
    final orderId = m.data['order_id']?.toString();
    final type = m.data['type']?.toString() ?? '';
    if (orderId == null || _alerts.claim(type, orderId)) {
      showAlert(
        title:
            m.notification?.title ?? m.data['title']?.toString() ?? 'Hungeri',
        body: m.notification?.body ?? m.data['body']?.toString() ?? '',
        data: m.data,
      );
    }
    onRefresh?.call();
  }

  /// Rings once for [type] on [orderId], whether FCM or polling saw it first.
  /// [type] is the push's `data.type`, e.g. `delivery_offer`.
  void alertOrder({
    required String type,
    required String orderId,
    required String title,
    required String body,
  }) {
    if (!_alerts.claim(type, orderId)) return;
    showAlert(
      title: title,
      body: body,
      data: {'type': type, 'order_id': orderId},
    );
  }

  /// Heads-up notification with sound on the `orders` channel.
  Future<void> showAlert({
    required String title,
    required String body,
    Map<String, dynamic> data = const {},
  }) async {
    try {
      await _show(_local, title: title, body: body, data: data);
    } catch (e) {
      // No notification permission: fall back to an in-app banner.
      AppSnack.info(title, body, onTap: () => _openFromTap(data));
    }
  }

  static Future<void> _show(
    FlutterLocalNotificationsPlugin local, {
    required String title,
    required String body,
    required Map<String, dynamic> data,
  }) => local.show(
    id: DateTime.now().millisecondsSinceEpoch.remainder(1 << 31),
    title: title,
    body: body,
    payload: jsonEncode(data),
    notificationDetails: NotificationDetails(
      android: AndroidNotificationDetails(
        _channel.id,
        _channel.name,
        channelDescription: _channel.description,
        importance: Importance.max,
        priority: Priority.high,
        category: AndroidNotificationCategory.message,
      ),
      iOS: const DarwinNotificationDetails(
        presentAlert: true,
        presentSound: true,
      ),
    ),
  );

  // ── Tap routing ─────────────────────────────────────────────────────────

  /// Dashboard calls this once it is on screen; replays a launch tap.
  void attachDashboard({
    required Future<void> Function() refresh,
    required void Function(String orderId) openOrder,
  }) {
    onRefresh = refresh;
    onOpenOrder = openOrder;
    final tap = _pendingTap;
    _pendingTap = null;
    if (tap != null) {
      Future.delayed(
        const Duration(milliseconds: 300),
        () => _openFromTap(tap),
      );
    }
  }

  void detachDashboard() {
    onRefresh = null;
    onOpenOrder = null;
  }

  Future<void> _openFromTap(Map<String, dynamic> data) async {
    final refresh = onRefresh;
    if (refresh == null) {
      _pendingTap = data; // not signed in / dashboard not up yet
      return;
    }
    await refresh();
    final orderId = data['order_id']?.toString();
    if (orderId != null && orderId.isNotEmpty) onOpenOrder?.call(orderId);
  }
}
