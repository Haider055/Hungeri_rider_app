import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:pusher_channels_flutter/pusher_channels_flutter.dart';
import '../utils/app_constants.dart';
import 'storage_service.dart';

/// Listens on private-users.{user_id}, the rider's own channel: it fires on
/// every new inbox notification. The socket only says *that* something
/// changed, so the caller re-fetches over REST. FCM covers the app closed.
/// A raw Pusher client binds event names without Echo's leading dot.
class PusherService {
  PusherService._();
  static final PusherService instance = PusherService._();

  final _pusher = PusherChannelsFlutter.getInstance();
  bool _initialised = false;
  String? _channel;

  void Function(String eventName, Map<String, dynamic> data)? onEvent;

  bool get isConfigured => AppConstants.pusherKey.isNotEmpty;

  Future<void> connect({required String userId}) async {
    if (!isConfigured) {
      debugPrint('[Pusher] pusherKey not set — relying on polling only.');
      return;
    }

    final channel = AppConstants.pusherChannel.replaceAll('{userId}', userId);
    if (_channel == channel) return;

    try {
      if (!_initialised) {
        await _pusher.init(
          apiKey: AppConstants.pusherKey,
          cluster: AppConstants.pusherCluster,
          onAuthorizer: _authorize,
          onEvent: _handleEvent,
          onConnectionStateChange: (current, previous) =>
              debugPrint('[Pusher] $previous → $current'),
          onSubscriptionSucceeded: (name, _) =>
              debugPrint('[Pusher] subscribed to $name'),
          onSubscriptionError: (message, e) =>
              debugPrint('[Pusher] subscription error: $message $e'),
          onError: (message, code, e) =>
              debugPrint('[Pusher] error $code: $message'),
        );
        _initialised = true;
      }
      if (_channel != null) {
        await _pusher.unsubscribe(channelName: _channel!);
      }
      await _pusher.subscribe(channelName: channel);
      await _pusher.connect();
      _channel = channel;
    } catch (e) {
      debugPrint('[Pusher] connect failed: $e');
    }
  }

  Future<void> disconnect() async {
    if (!_initialised) return;
    try {
      if (_channel != null) {
        await _pusher.unsubscribe(channelName: _channel!);
      }
      await _pusher.disconnect();
    } catch (e) {
      debugPrint('[Pusher] disconnect failed: $e');
    }
    _channel = null;
  }

  void _handleEvent(PusherEvent event) {
    if (event.eventName.startsWith('pusher:')) return;
    debugPrint('[Pusher] ${event.eventName}: ${event.data}');
    Map<String, dynamic> data = {};
    try {
      final decoded = event.data is String
          ? jsonDecode(event.data as String)
          : event.data;
      if (decoded is Map) data = decoded.cast<String, dynamic>();
    } catch (_) {}
    onEvent?.call(event.eventName, data);
  }

  /// Private channels are signed by the backend using the rider's token.
  Future<dynamic> _authorize(
    String channelName,
    String socketId,
    dynamic options,
  ) async {
    final token = await StorageService.instance.getToken();
    final res = await http.post(
      Uri.parse(AppConstants.pusherAuthUrl),
      headers: {'Accept': 'application/json', 'Authorization': 'Bearer $token'},
      body: {'socket_id': socketId, 'channel_name': channelName},
    );
    if (res.statusCode != 200) {
      debugPrint('[Pusher] auth ${res.statusCode}: ${res.body}');
      return null;
    }
    return jsonDecode(res.body);
  }
}
