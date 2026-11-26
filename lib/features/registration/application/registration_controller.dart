import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/utils/validators.dart';
import '../../../shared/models/submit_state.dart';
import '../../authentication/application/auth_controller.dart';
import '../data/repositories/registration_repository_impl.dart';
import '../domain/entities/registration_request.dart';
import '../domain/repositories/registration_repository.dart';

/// Drives registration, OTP verification and password recovery.
/// Each action returns success so screens can decide navigation / messaging.
class RegistrationController extends AutoDisposeNotifier<SubmitState> {
  @override
  SubmitState build() => const SubmitState();

  RegistrationRepository get _repo =>
      ref.read(registrationRepositoryProvider);

  Future<T?> _run<T>(Future<T> Function() action) async {
    state = const SubmitState(isSubmitting: true);
    try {
      final result = await action();
      state = const SubmitState();
      return result;
    } on AppException catch (e) {
      state = SubmitState(error: e);
      return null;
    }
  }

  Future<OtpChallenge?> register(RegistrationRequest request) => _run(
        () => _repo.register(RegistrationRequest(
          fullName: request.fullName,
          phone: Validators.normalizePhone(request.phone),
          password: request.password,
          role: request.role,
          email: request.email,
          businessName: request.businessName,
          locale: request.locale,
        )),
      );

  /// On success the session is stored and the auth state flips to
  /// authenticated; the router redirect then opens the role home.
  Future<bool> verifyOtp(String phone, String code) async {
    final user = await _run(() => _repo.verifyOtp(phone: phone, code: code));
    if (user == null) return false;
    // Auth state last: it triggers a redirect that disposes this controller.
    ref.read(authControllerProvider.notifier).setAuthenticated(user);
    return true;
  }

  Future<bool> resendOtp(String phone) async =>
      await _run(() async {
        await _repo.resendOtp(phone);
        return true;
      }) ??
      false;

  Future<bool> forgotPassword(String phone) async =>
      await _run(() async {
        await _repo.forgotPassword(Validators.normalizePhone(phone));
        return true;
      }) ??
      false;

  Future<bool> resetPassword({
    required String phone,
    required String code,
    required String newPassword,
  }) async =>
      await _run(() async {
        await _repo.resetPassword(
            phone: phone, code: code, newPassword: newPassword);
        return true;
      }) ??
      false;
}

final registrationControllerProvider =
    NotifierProvider.autoDispose<RegistrationController, SubmitState>(
  RegistrationController.new,
);
