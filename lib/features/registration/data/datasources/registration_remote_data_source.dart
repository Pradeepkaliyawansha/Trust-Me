import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/api_guard.dart';
import '../../../../core/network/auth_interceptor.dart';
import '../../../../core/network/network_providers.dart';
import '../../../authentication/data/models/auth_response_model.dart';
import '../../domain/entities/registration_request.dart';
import '../models/otp_challenge_model.dart';

class RegistrationRemoteDataSource {
  RegistrationRemoteDataSource(this._dio);

  final Dio _dio;

  Options get _noAuth => Options(extra: {AuthInterceptor.skipAuthKey: true});

  Future<OtpChallengeModel> register(RegistrationRequest r) => guardApi(() async {
        final res = await _dio.post<Map<String, dynamic>>(
          '/auth/register',
          data: {
            'fullName': r.fullName.trim(),
            'phone': r.phone,
            'password': r.password,
            'role': r.role.apiValue,
            'locale': r.locale,
            if (r.email != null && r.email!.trim().isNotEmpty)
              'email': r.email!.trim(),
            if (r.businessName != null && r.businessName!.trim().isNotEmpty)
              'businessName': r.businessName!.trim(),
          },
          options: _noAuth,
        );
        return OtpChallengeModel.fromJson(res.data!);
      });

  Future<AuthResponseModel> verifyOtp(String phone, String code) =>
      guardApi(() async {
        final res = await _dio.post<Map<String, dynamic>>(
          '/auth/otp/verify',
          data: {'phone': phone, 'code': code},
          options: _noAuth,
        );
        return AuthResponseModel.fromJson(res.data!);
      });

  Future<void> resendOtp(String phone) => guardApi(() async {
        await _dio.post<void>('/auth/otp/resend',
            data: {'phone': phone}, options: _noAuth);
      });

  Future<void> forgotPassword(String phone) => guardApi(() async {
        await _dio.post<void>('/auth/password/forgot',
            data: {'phone': phone}, options: _noAuth);
      });

  Future<void> resetPassword(String phone, String code, String newPassword) =>
      guardApi(() async {
        await _dio.post<void>(
          '/auth/password/reset',
          data: {'phone': phone, 'code': code, 'newPassword': newPassword},
          options: _noAuth,
        );
      });
}

final registrationRemoteDataSourceProvider =
    Provider<RegistrationRemoteDataSource>(
  (ref) => RegistrationRemoteDataSource(ref.watch(apiClientProvider)),
);
