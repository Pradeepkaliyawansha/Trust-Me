import 'nic_status.dart';
import 'user_role.dart';

class AuthUser {
  const AuthUser({
    required this.id,
    required this.fullName,
    required this.phone,
    required this.role,
    this.email,
    this.isVerified = false,
    this.nicStatus = NicStatus.notSubmitted,
    this.locale = 'en',
    this.tenantId,
  });

  final String id;
  final String fullName;
  final String phone;
  final UserRole role;
  final String? email;

  /// Phone number verified by OTP.
  final bool isVerified;
  final NicStatus nicStatus;
  final String locale;

  /// Business / lender workspace this user owns (null for customers).
  final String? tenantId;
}
