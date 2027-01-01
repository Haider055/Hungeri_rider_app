class AppRoutes {
  AppRoutes._();

  static const String splash = '/';
  static const String login = '/login';
  static const String dashboard = '/dashboard';
  static const String orderDetail = '/order-detail';

  static const String earnings = '/earnings';
  static const String profile = '/profile';
  static const String register = '/register';
  static const String signup = '/signup';

  static const List<String> protected = [
    dashboard,
    orderDetail,
    earnings,
    profile,
    signup,
  ];
}
