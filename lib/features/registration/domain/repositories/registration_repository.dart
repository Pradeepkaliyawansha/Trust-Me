import '../../../authentication/domain/entities/auth_user.dart';
import '../entities/registration_request.dart';

/// Registration and OTP-based account recovery.
abstract class RegistrationRepository {
  Future<OtpChallenge> register(RegistrationRequest request);

  /// Verifies the code, stores the session securely and returns the user.
  Future<AuthUser> verifyOtp({required String phone, required String code});

  Future<void> resendOtp(String phone);
  Future<void> forgotPassword(String phone);
  Future<void> resetPassword({
    required String phone,
    required String code,
    required String newPassword,
  });
}
