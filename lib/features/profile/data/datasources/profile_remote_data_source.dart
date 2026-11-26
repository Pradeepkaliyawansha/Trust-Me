import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/api_guard.dart';
import '../../../../core/network/network_providers.dart';
import '../../../authentication/data/models/auth_user_model.dart';

class ProfileRemoteDataSource {
  ProfileRemoteDataSource(this._dio);

  final Dio _dio;

  /// Only provided fields are sent. An empty email string clears the email.
  Future<AuthUserModel> updateProfile(Map<String, dynamic> patch) =>
      guardApi(() async {
        final res = await _dio.patch<Map<String, dynamic>>('/users/me', data: patch);
        return AuthUserModel.fromJson(res.data!);
      });

  Future<AuthUserModel> submitNic(String nic) => guardApi(() async {
        final res = await _dio.post<Map<String, dynamic>>(
          '/users/me/nic',
          data: {'nicNumber': nic},
        );
        return AuthUserModel.fromJson(res.data!);
      });
}

final profileRemoteDataSourceProvider = Provider<ProfileRemoteDataSource>(
  (ref) => ProfileRemoteDataSource(ref.watch(apiClientProvider)),
);
