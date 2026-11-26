import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/storage/storage_providers.dart';
import '../../../../core/storage/token_storage.dart';
import '../../../authentication/domain/entities/auth_user.dart';
import '../../domain/entities/registration_request.dart';
import '../../domain/repositories/registration_repository.dart';
import '../datasources/registration_remote_data_source.dart';

class RegistrationRepositoryImpl implements RegistrationRepository {
  RegistrationRepositoryImpl(this._remote, this._tokens);

  final RegistrationRemoteDataSource _remote;
  final TokenStorage _tokens;

  @override
  Future<OtpChallenge> register(RegistrationRequest request) async =>
      (await _remote.register(request)).toEntity();

  @override
  Future<AuthUser> verifyOtp({required String phone, required String code}) async {
    final res = await _remote.verifyOtp(phone, code);
    await _tokens.save(
      accessToken: res.accessToken,
      refreshToken: res.refreshToken,
    );
    await _tokens.writeCachedUser(jsonEncode(res.user.toJson()));
    return res.user.toEntity();
  }

  @override
  Future<void> resendOtp(String phone) => _remote.resendOtp(phone);

  @override
  Future<void> forgotPassword(String phone) => _remote.forgotPassword(phone);

  @override
  Future<void> resetPassword({
    required String phone,
    required String code,
    required String newPassword,
  }) =>
      _remote.resetPassword(phone, code, newPassword);
}

final registrationRepositoryProvider = Provider<RegistrationRepository>(
  (ref) => RegistrationRepositoryImpl(
    ref.watch(registrationRemoteDataSourceProvider),
    ref.watch(tokenStorageProvider),
  ),
);
