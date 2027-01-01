import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:geolocator/geolocator.dart';
import 'package:get/get.dart';

import 'api_service.dart';

/// Why the location is not being sent, for the banner on the dashboard.
enum LocationIssue { none, serviceOff, denied, deniedForever }

/// Sends the rider's position (PUT /rider/location) while they are online or
/// carrying an order. The customer's live map, the distance on each offer and
/// dispatch all read it.
///
/// Riders navigate in Google Maps, so it has to keep going with this app in
/// the background. Android does that with a foreground service and its
/// permanent notification, iOS with the `location` background mode. Both only
/// need the "while using the app" permission, because it always starts with
/// the app on screen.
class LocationService {
  LocationService._();
  static final LocationService instance = LocationService._();

  /// The guide asks for a ping every 10 to 30 seconds; the limit is 60 a minute.
  static const Duration interval = Duration(seconds: 15);

  final Rx<LocationIssue> issue = LocationIssue.none.obs;

  StreamSubscription<Position>? _sub;
  DateTime? _lastSent;
  bool _sending = false;
  bool _wanted = false;
  bool _starting = false;

  /// Whether the phone may ask with its own permission prompt. Used to show
  /// our explanation first.
  Future<bool> get needsPermission async =>
      await Geolocator.checkPermission() == LocationPermission.denied;

  /// Shows the phone's permission prompt when it has not been answered yet.
  Future<void> requestPermission() async {
    if (await needsPermission) await Geolocator.requestPermission();
    await _check();
  }

  /// Opens the settings page that fixes [issue].
  Future<void> openSettings() async {
    if (issue.value == LocationIssue.serviceOff) {
      await Geolocator.openLocationSettings();
    } else {
      await Geolocator.openAppSettings();
    }
  }

  /// Starts or stops to match. Safe to call on every refresh.
  Future<void> sync({required bool wanted}) async {
    _wanted = wanted;
    if (!wanted) return stop();
    if (_sub != null || _starting) return;
    // Android refuses to start a location service from the background; the
    // refresh on resume tries again.
    // (Null means the phone has not reported a state yet, at launch.)
    final state = WidgetsBinding.instance.lifecycleState;
    if (state != null && state != AppLifecycleState.resumed) return;
    _starting = true;
    try {
      if (!await _check() || !_wanted) return;
      _sub = Geolocator.getPositionStream(locationSettings: _settings()).listen(
        _send,
        onError: (Object e) {
          debugPrint('[Location] stream stopped: $e');
          _cancel();
          _check();
        },
        cancelOnError: true,
      );
    } catch (e) {
      debugPrint('[Location] could not start: $e');
    } finally {
      _starting = false;
    }
  }

  Future<void> stop() async {
    _wanted = false;
    issue.value = LocationIssue.none;
    await _cancel();
  }

  Future<void> _cancel() async {
    final sub = _sub;
    _sub = null;
    _lastSent = null;
    await sub?.cancel();
  }

  Future<bool> _check() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      issue.value = LocationIssue.serviceOff;
      return false;
    }
    final permission = await Geolocator.checkPermission();
    issue.value = switch (permission) {
      LocationPermission.denied ||
      LocationPermission.unableToDetermine => LocationIssue.denied,
      LocationPermission.deniedForever => LocationIssue.deniedForever,
      _ => LocationIssue.none,
    };
    return issue.value == LocationIssue.none;
  }

  LocationSettings _settings() => Platform.isIOS
      ? AppleSettings(
          accuracy: LocationAccuracy.high,
          activityType: ActivityType.automotiveNavigation,
          pauseLocationUpdatesAutomatically: false,
          showBackgroundLocationIndicator: true,
        )
      : AndroidSettings(
          accuracy: LocationAccuracy.high,
          intervalDuration: interval,
          foregroundNotificationConfig: const ForegroundNotificationConfig(
            notificationTitle: 'Sharing your location',
            notificationText:
                'Hungeri uses it while you are online or on a delivery.',
            notificationChannelName: 'Location while working',
            enableWakeLock: true,
            setOngoing: true,
          ),
        );

  Future<void> _send(Position p) async {
    // iOS reports about once a second, whatever interval we would like.
    final now = DateTime.now();
    final last = _lastSent;
    if (_sending ||
        (last != null &&
            now.difference(last) < interval - const Duration(seconds: 2))) {
      return;
    }
    _sending = true;
    _lastSent = now;
    try {
      await ApiService.instance.put('/location', {
        'latitude': p.latitude,
        'longitude': p.longitude,
      });
    } catch (e) {
      // One missed ping is fine, the next one carries the newer position.
      // A session that ended is handled by the dashboard's own refresh.
      debugPrint('[Location] ping failed: $e');
    } finally {
      _sending = false;
    }
  }
}
