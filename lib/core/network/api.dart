import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/authentication/application/auth_controller.dart';
import 'api_guard.dart';
import 'network_providers.dart';

/// Thin JSON access for the finance features.
class Api {
  Api(this._dio);

  final Dio _dio;

  Future<dynamic> get(String path) =>
      guardApi(() async => (await _dio.get<dynamic>(path)).data);

  Future<dynamic> post(String path, [Map<String, dynamic>? body]) =>
      guardApi(() async => (await _dio.post<dynamic>(path, data: body)).data);

  Future<dynamic> patch(String path, Map<String, dynamic> body) =>
      guardApi(() async => (await _dio.patch<dynamic>(path, data: body)).data);
}

final apiProvider = Provider<Api>((ref) => Api(ref.watch(apiClientProvider)));

/// Cached GET keyed by path. Rebuilt on user change so data never crosses accounts.
final apiGetProvider = FutureProvider.autoDispose.family<dynamic, String>((
  ref,
  path,
) {
  ref.watch(authControllerProvider.select((s) => s.user?.id));
  return ref.watch(apiProvider).get(path);
});
