class Routes {
  const Routes._();

  static const splash = '/splash';
  static const login = '/login';
  static const register = '/register';
  static const forgotPassword = '/forgot-password';
  static const otp = '/otp';
  static const resetPassword = '/reset-password';
  static const profile = '/profile';
  static const nic = '/nic';

  static const business = '/business';
  static const lender = '/lender';
  static const customer = '/customer';
  static const admin = '/admin';

  static const customers = '/customers';
  static const rentals = '/rentals';
  static const notifications = '/notifications';
  static const disputes = '/disputes';
  static const settings = '/settings';

  static String customerAccounts(String id) => '$customers/$id';
  static String account(String id, {required bool staff}) =>
      '/accounts/$id?staff=$staff';
  static String agreement(String id, {required bool staff}) =>
      '/accounts/$id/agreement?staff=$staff';

  static String otpLocation(String phone) =>
      '$otp?phone=${Uri.encodeQueryComponent(phone)}';

  static String resetLocation(String phone) =>
      '$resetPassword?phone=${Uri.encodeQueryComponent(phone)}';
}
