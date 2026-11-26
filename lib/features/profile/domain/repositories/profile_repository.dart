import '../../../authentication/domain/entities/auth_user.dart';

abstract class ProfileRepository {
  Future<AuthUser> updateProfile({String? fullName, String? email, String? locale});

  /// Queues the NIC for administrator verification (it is never auto-verified).
  Future<AuthUser> submitNic(String nic);
}
