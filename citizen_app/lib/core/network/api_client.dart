import 'package:dio/dio.dart';

import '../config/server_config.dart';
import '../storage/session_store.dart';
import 'api_exception.dart';

class ApiClient {
  ApiClient._();

  static final ApiClient instance = ApiClient._();

  late final Dio dio =
      Dio(
          BaseOptions(
            baseUrl: ServerConfig.baseUrl,
            connectTimeout: ServerConfig.connectTimeout,
            receiveTimeout: ServerConfig.receiveTimeout,
            sendTimeout: const Duration(seconds: 30),
            headers: {'Accept': 'application/json'},
          ),
        )
        ..interceptors.add(
          InterceptorsWrapper(
            onRequest: (options, handler) async {
              final token = await SessionStore.getToken();

              if (token != null && token.isNotEmpty) {
                options.headers['Authorization'] = 'Bearer $token';
              }

              handler.next(options);
            },
            onError: (error, handler) async {
              final response = error.response?.data;

              if (response is Map<String, dynamic>) {
                final errorData = response['error'];

                if (errorData is Map<String, dynamic>) {
                  final code = errorData['code']?.toString();

                  if ([
                    'TOKEN_EXPIRED',
                    'TOKEN_INVALID',
                    'TOKEN_MISSING',
                    'ACCOUNT_UNAVAILABLE',
                  ].contains(code)) {
                    await SessionStore.clear();
                  }
                }
              }

              handler.next(error);
            },
          ),
        );

  Future<dynamic> get(
    String path, {
    Map<String, dynamic>? queryParameters,
  }) async {
    try {
      final response = await dio.get(path, queryParameters: queryParameters);
      return response.data;
    } on DioException catch (error) {
      throw _handleError(error);
    }
  }

  Future<dynamic> post(String path, {dynamic data, Options? options}) async {
    try {
      final response = await dio.post(path, data: data, options: options);
      return response.data;
    } on DioException catch (error) {
      throw _handleError(error);
    }
  }

  Future<dynamic> put(String path, {dynamic data}) async {
    try {
      final response = await dio.put(path, data: data);
      return response.data;
    } on DioException catch (error) {
      throw _handleError(error);
    }
  }

  Future<dynamic> patch(String path, {dynamic data}) async {
    try {
      final response = await dio.patch(path, data: data);
      return response.data;
    } on DioException catch (error) {
      throw _handleError(error);
    }
  }

  Future<dynamic> delete(String path) async {
    try {
      final response = await dio.delete(path);
      return response.data;
    } on DioException catch (error) {
      throw _handleError(error);
    }
  }

  ApiException _handleError(DioException error) {
    if (error.response != null) {
      return ApiException.fromResponse(
        error.response?.statusCode,
        error.response?.data,
      );
    }

    if (error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.receiveTimeout ||
        error.type == DioExceptionType.sendTimeout) {
      return const ApiException(
        message: 'The server took too long to respond.',
      );
    }

    return const ApiException(
      message:
          'Cannot connect to the Rescue 1122 server. Check your internet connection and server address.',
    );
  }
}
