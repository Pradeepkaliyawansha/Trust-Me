import '../../../authentication/domain/entities/user_role.dart';

class RegistrationRequest {
  const RegistrationRequest({
    required this.fullName,
    required this.phone,
    required this.password,
    required this.role,
    this.email,
    this.businessName,
    this.locale = 'en',
  });

  final String fullName;

  /// E.164, already normalized.
  final String phone;
  final String password;
  final UserRole role;
  final String? email;
  final String? businessName;
  final String locale;
}

class OtpChallenge {
  const OtpChallenge({required this.phone, required this.expiresInSeconds});

  final String phone;
  final int expiresInSeconds;
}
