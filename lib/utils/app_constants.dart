class AppConstants {
  AppConstants._();

  static const String hostUrl =
      'https://chocolate-pheasant-698535.hostingersite.com';
  static const String apiRoot = '$hostUrl/api/v1';

  /// Every rider endpoint is relative to this. A path outside the /rider
  /// prefix is a 404 (or deprecated), so the prefix lives here only.
  static const String baseUrl = '$apiRoot/rider';

  static const String tokenKey = 'rider_auth_token';
  static const String userKey = 'rider_user_data';
  static const String deviceIdKey = 'rider_device_id';

  // Rider sign-in. Required: phone, password, device_name (phone_country
  // optional, defaults to PK). Push is registered separately via /devices.
  static const String loginPath = '/auth/login';
  static const String registerPath = '/auth/register';

  // Whether sign-up needs an SMS code. Public, outside the /rider prefix.
  static const String otpStatusUrl = '$apiRoot/auth/otp';

  // ── Pusher Channels ───────────────────────────────────────────────────────
  // Public values (the secret stays on the server).
  static const String pusherKey = '24f8be8a0ba8998cb3d1';
  static const String pusherCluster = 'ap2';

  // The only channel a rider may join: fires on every new inbox notification
  // (offers, assignments, approval). {userId} is the signed-in user's id.
  static const String pusherChannel = 'private-users.{userId}';

  // Outside the /rider prefix on purpose.
  static const String pusherAuthUrl = '$apiRoot/broadcasting/auth';

  // Fallback refresh while the deliveries screen is open (doc: 30–60s).
  static const Duration pollInterval = Duration(seconds: 30);
}
