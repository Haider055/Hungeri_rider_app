class AppRoutes {
  AppRoutes._();

  static const String splash = '/';
  static const String login = '/login';
  static const String dashboard = '/dashboard';
  static const String orderDetail = '/order-detail';

  static const List<String> protected = [dashboard, orderDetail];
}
