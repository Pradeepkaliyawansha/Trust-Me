import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/storage/storage_providers.dart';
import '../../../../core/storage/token_storage.dart';
import '../../../authentication/data/models/auth_user_model.dart';
import '../../../authentication/domain/entities/auth_user.dart';
import '../../domain/repositories/profile_repository.dart';
import '../datasources/profile_remote_data_source.dart';

class ProfileRepositoryImpl implements ProfileRepository {
  ProfileRepositoryImpl(this._remote, this._tokens);

  final ProfileRemoteDataSource _remote;
  final TokenStorage _tokens;

  Future<AuthUser> _cache(AuthUserModel model) async {
    // Keep the offline-start profile in sync with the server.
    await _tokens.writeCachedUser(jsonEncode(model.toJson()));
    return model.toEntity();
  }

  @override
  Future<AuthUser> updateProfile({String? fullName, String? email, String? locale}) =>
      _remote.updateProfile({
        if (fullName != null) 'fullName': fullName.trim(),
        if (email != null) 'email': email.trim(),
        if (locale != null) 'locale': locale,
      }).then(_cache);

  @override
  Future<AuthUser> submitNic(String nic) => _remote.submitNic(nic.trim()).then(_cache);
}

final profileRepositoryProvider = Provider<ProfileRepository>(
  (ref) => ProfileRepositoryImpl(
    ref.watch(profileRemoteDataSourceProvider),
    ref.watch(tokenStorageProvider),
  ),
);
