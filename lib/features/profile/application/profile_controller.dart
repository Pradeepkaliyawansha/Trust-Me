import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_exception.dart';
import '../../../shared/models/submit_state.dart';
import '../../authentication/application/auth_controller.dart';
import '../../authentication/domain/entities/auth_user.dart';
import '../data/repositories/profile_repository_impl.dart';

class ProfileController extends AutoDisposeNotifier<SubmitState> {
  @override
  SubmitState build() => const SubmitState();

  Future<bool> _run(Future<AuthUser> Function() action) async {
    state = const SubmitState(isSubmitting: true);
    try {
      final user = await action();
      state = const SubmitState();
      // Refresh the signed-in user everywhere (home banner, profile, ...).
      ref.read(authControllerProvider.notifier).setAuthenticated(user);
      return true;
    } on AppException catch (e) {
      state = SubmitState(error: e);
      return false;
    }
  }

  Future<bool> updateProfile({String? fullName, String? email, String? locale}) =>
      _run(() => ref.read(profileRepositoryProvider).updateProfile(
            fullName: fullName,
            email: email,
            locale: locale,
          ));

  Future<bool> submitNic(String nic) =>
      _run(() => ref.read(profileRepositoryProvider).submitNic(nic));
}

final profileControllerProvider =
    NotifierProvider.autoDispose<ProfileController, SubmitState>(
  ProfileController.new,
);
