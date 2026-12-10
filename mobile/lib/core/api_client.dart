import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import 'config.dart';
import 'storage.dart';

String extractApiError(
  Object error, [
  String fallback = 'Something went wrong. Please try again.',
]) {
  if (error is DioException) {
    final data = error.response?.data;
    if (data is Map) {
      final detail = data['detail'];
      if (detail is String && detail.trim().isNotEmpty) {
        return detail.trim();
      }
      if (detail is Map && detail['message'] is String) {
        return (detail['message'] as String).trim();
      }
      if (detail is List && detail.isNotEmpty) {
        final first = detail.first;
        if (first is Map && first['msg'] is String) {
          return (first['msg'] as String).trim();
        }
      }
      if (data['message'] is String &&
          (data['message'] as String).trim().isNotEmpty) {
        return (data['message'] as String).trim();
      }
    }
    if (error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.receiveTimeout) {
      return 'Server is waking up or timed out. Please retry in a few seconds.';
    }
    if (error.type == DioExceptionType.connectionError) {
      return 'Unable to reach Q.I.L.T server. Check your internet connection.';
    }
    return error.message ?? fallback;
  }
  final text = error.toString().replaceFirst('Exception: ', '').trim();
  return text.isEmpty ? fallback : text;
}

class ApiClient {
  ApiClient({required this._storage, Dio? dio})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              baseUrl: AppConfig.apiBaseUrl,
              connectTimeout: const Duration(seconds: 45),
              receiveTimeout: const Duration(seconds: 45),
              sendTimeout: const Duration(seconds: 45),
              headers: const {'Accept': 'application/json'},
            ),
          ) {
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          if (_accessToken != null &&
              options.extra['skipAuth'] != true &&
              !options.headers.containsKey('Authorization')) {
            options.headers['Authorization'] = 'Bearer $_accessToken';
          }
          if (_activeCompanyId != null &&
              options.extra['skipCompanyHeader'] != true &&
              !options.headers.containsKey('X-Company-Id')) {
            options.headers['X-Company-Id'] = '$_activeCompanyId';
          }
          handler.next(options);
        },
        onError: (err, handler) async {
          final status = err.response?.statusCode;
          final request = err.requestOptions;
          final alreadyRetried = request.extra['retried'] == true;
          final skipRefresh = request.extra['skipRefresh'] == true;
          if (status == 401 &&
              !alreadyRetried &&
              !skipRefresh &&
              _refreshToken != null) {
            final ok = await _refreshTokens();
            if (ok && _accessToken != null) {
              request.extra['retried'] = true;
              request.headers['Authorization'] = 'Bearer $_accessToken';
              try {
                final retryRes = await _dio.fetch<dynamic>(request);
                handler.resolve(retryRes);
                return;
              } catch (retryErr) {
                if (retryErr is DioException) {
                  handler.next(retryErr);
                  return;
                }
              }
            }
          }
          handler.next(err);
        },
      ),
    );
  }

  final LocalStorage _storage;
  final Dio _dio;

  String? _accessToken;
  String? _refreshToken;
  int? _activeCompanyId;
  Completer<bool>? _refreshCompleter;

  void Function()? onSessionExpired;

  int? get activeCompanyId => _activeCompanyId;

  void setSessionTokens({
    required String? accessToken,
    required String? refreshToken,
  }) {
    _accessToken = accessToken;
    _refreshToken = refreshToken;
  }

  void setActiveCompanyId(int? companyId) {
    _activeCompanyId = companyId;
  }

  Future<bool> _refreshTokens() async {
    if (_refreshCompleter != null) {
      return _refreshCompleter!.future;
    }
    final refresh = _refreshToken;
    if (refresh == null || refresh.isEmpty) {
      onSessionExpired?.call();
      return false;
    }
    final completer = Completer<bool>();
    _refreshCompleter = completer;
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        '/auth/refresh',
        data: {'refresh_token': refresh},
        options: Options(
          extra: {'skipAuth': true, 'skipRefresh': true, 'skipCompanyHeader': true},
        ),
      );
      final body = res.data ?? const <String, dynamic>{};
      final nextAccess = body['access_token'] as String?;
      final nextRefresh = body['refresh_token'] as String?;
      if (nextAccess == null || nextRefresh == null) {
        throw StateError('Malformed refresh response');
      }
      _accessToken = nextAccess;
      _refreshToken = nextRefresh;
      await _storage.writeTokens(
        accessToken: nextAccess,
        refreshToken: nextRefresh,
      );
      completer.complete(true);
      return true;
    } catch (_) {
      _accessToken = null;
      _refreshToken = null;
      await _storage.clearTokens();
      onSessionExpired?.call();
      completer.complete(false);
      return false;
    } finally {
      _refreshCompleter = null;
    }
  }

  Future<dynamic> get(
    String path, {
    Map<String, dynamic>? query,
    bool skipCompanyHeader = false,
  }) async {
    final res = await _dio.get<dynamic>(
      path,
      queryParameters: query,
      options: Options(extra: {'skipCompanyHeader': skipCompanyHeader}),
    );
    return res.data;
  }

  Future<dynamic> post(
    String path, {
    dynamic data,
    Map<String, dynamic>? query,
    bool skipAuth = false,
    bool skipCompanyHeader = false,
  }) async {
    final res = await _dio.post<dynamic>(
      path,
      data: data,
      queryParameters: query,
      options: Options(
        extra: {'skipAuth': skipAuth, 'skipCompanyHeader': skipCompanyHeader},
      ),
    );
    return res.data;
  }

  Future<dynamic> put(
    String path, {
    dynamic data,
    Map<String, dynamic>? query,
  }) async {
    final res = await _dio.put<dynamic>(
      path,
      data: data,
      queryParameters: query,
    );
    return res.data;
  }

  Future<dynamic> patch(String path, {dynamic data}) async {
    final res = await _dio.patch<dynamic>(path, data: data);
    return res.data;
  }

  Future<dynamic> delete(String path) async {
    final res = await _dio.delete<dynamic>(path);
    return res.data;
  }

  Future<(Uint8List bytes, String? filename, String? contentType)> downloadBytes(
    String path, {
    Map<String, dynamic>? query,
  }) async {
    final res = await _dio.get<List<int>>(
      path,
      queryParameters: query,
      options: Options(responseType: ResponseType.bytes),
    );
    final rawBytes = res.data ?? const <int>[];
    final disposition = res.headers.value('content-disposition');
    String? filename;
    if (disposition != null) {
      final match = RegExp(
        r'filename\*?=(?:UTF-8' "''" r')?"?([^";\r\n]+)"?',
        caseSensitive: false,
      ).firstMatch(disposition);
      if (match != null) {
        filename = Uri.decodeComponent(match.group(1)!.trim());
      }
    }
    return (
      Uint8List.fromList(rawBytes),
      filename,
      res.headers.value('content-type'),
    );
  }
}
