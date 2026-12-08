import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../config/app_config.dart';
import 'api_exception.dart';

typedef JsonMap = Map<String, dynamic>;

class ApiDownload {
  const ApiDownload({
    required this.bytes,
    required this.contentType,
    required this.fileName,
  });

  final Uint8List bytes;
  final String contentType;
  final String fileName;
}

/// Owns all API traffic and keeps the server session cookie out of UI state.
class ApiClient {
  ApiClient({
    required this._secureStorage,
    required this._onSessionExpired,
    Dio? dio,
  }) : _dio =
           dio ??
           Dio(
             BaseOptions(
               baseUrl: AppConfig.apiBaseUrl,
               connectTimeout: const Duration(seconds: 90),
               receiveTimeout: const Duration(seconds: 90),
               sendTimeout: const Duration(seconds: 30),
               headers: const {
                 'Accept': 'application/json',
                 'Content-Type': 'application/json',
               },
             ),
           ) {
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final cookie = await _secureStorage.read(key: _sessionCookieKey);
          if (cookie != null && cookie.isNotEmpty) {
            options.headers['Cookie'] = cookie;
          }
          handler.next(options);
        },
        onResponse: (response, handler) async {
          await _captureSessionCookie(response.headers);
          handler.next(response);
        },
        onError: (error, handler) async {
          final isPublicRequest =
              error.requestOptions.extra['allowUnauthenticated'] == true;
          if (error.response?.statusCode == 401 && !isPublicRequest) {
            await clearSession();
            _onSessionExpired();
          }
          handler.next(error);
        },
      ),
    );
  }

  static const _sessionCookieKey = 'vestry.session.cookie';

  final FlutterSecureStorage _secureStorage;
  final void Function() _onSessionExpired;
  final Dio _dio;

  Future<bool> get hasSession async =>
      (await _secureStorage.read(key: _sessionCookieKey))?.isNotEmpty ?? false;

  Future<Object?> getJson(
    String path, {
    Map<String, Object?>? queryParameters,
    bool allowUnauthenticated = false,
  }) => _request(
    () => _dio.get<Object?>(
      path,
      queryParameters: queryParameters,
      options: _options(allowUnauthenticated),
    ),
  );

  Future<Object?> postJson(
    String path, {
    Object? data,
    bool allowUnauthenticated = false,
  }) => _request(
    () => _dio.post<Object?>(
      path,
      data: data,
      options: _options(allowUnauthenticated),
    ),
  );

  Future<Object?> patchJson(String path, {Object? data}) =>
      _request(() => _dio.patch<Object?>(path, data: data));

  Future<Object?> putBytes(
    String path, {
    required Uint8List bytes,
    required String contentType,
  }) => _request(
    () => _dio.put<Object?>(
      path,
      data: bytes,
      options: Options(contentType: contentType),
    ),
  );

  Future<Object?> delete(String path) =>
      _request(() => _dio.delete<Object?>(path));

  Future<ApiDownload> getDownload(
    String path, {
    Map<String, Object?>? queryParameters,
  }) async {
    try {
      final response = await _dio.get<List<int>>(
        path,
        queryParameters: queryParameters,
        options: Options(
          responseType: ResponseType.bytes,
          headers: const {'Accept': '*/*'},
        ),
      );
      final contentType = response.headers
          .value('content-type')
          ?.split(';')
          .first
          .trim()
          .toLowerCase();
      final fileName = _contentDispositionFileName(
        response.headers.value('content-disposition'),
      );
      if (contentType == null || fileName == null) {
        throw const FormatException(
          'The report response is missing its content type or filename.',
        );
      }
      return ApiDownload(
        bytes: Uint8List.fromList(response.data ?? const <int>[]),
        contentType: contentType,
        fileName: fileName,
      );
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  String? _contentDispositionFileName(String? header) {
    if (header == null) return null;
    final encoded = RegExp(
      r"(?:^|;)\s*filename\*\s*=\s*UTF-8''([^;]+)",
      caseSensitive: false,
    ).firstMatch(header)?.group(1);
    final plain = RegExp(
      r'(?:^|;)\s*filename\s*=\s*(?:"([^"]+)"|([^;]+))',
      caseSensitive: false,
    ).firstMatch(header);
    final raw = encoded ?? plain?.group(1) ?? plain?.group(2)?.trim();
    if (raw == null || raw.isEmpty) return null;
    final decoded = encoded == null ? raw : Uri.decodeComponent(raw);
    final safeName = decoded.split(RegExp(r'[/\\]')).last.trim();
    if (safeName.isEmpty || safeName == '.' || safeName == '..') return null;
    return safeName;
  }

  Future<void> logout() async {
    try {
      await postJson('/auth/logout');
    } finally {
      await clearSession();
    }
  }

  Future<void> clearSession() => _secureStorage.delete(key: _sessionCookieKey);

  Options _options(bool allowUnauthenticated) =>
      Options(extra: {'allowUnauthenticated': allowUnauthenticated});

  Future<Object?> _request(Future<Response<Object?>> Function() request) async {
    try {
      return (await request()).data;
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  Future<void> _captureSessionCookie(Headers headers) async {
    final values = headers.map['set-cookie'];
    if (values == null || values.isEmpty) return;

    final cookies = <String, String>{};
    final previous = await _secureStorage.read(key: _sessionCookieKey);
    if (previous != null) {
      for (final pair in previous.split('; ')) {
        final separator = pair.indexOf('=');
        if (separator > 0) {
          cookies[pair.substring(0, separator)] = pair.substring(separator + 1);
        }
      }
    }

    for (final header in values) {
      final segments = header.split(';');
      if (segments.isEmpty) continue;
      final first = segments.first.trim();
      final separator = first.indexOf('=');
      if (separator <= 0) continue;

      final name = first.substring(0, separator).trim();
      if (name != 'vestry.sid') continue;
      final value = first.substring(separator + 1).trim();
      final expires = segments.any(
        (segment) => segment.trim().toLowerCase() == 'max-age=0',
      );
      if (expires || value.isEmpty) {
        cookies.remove(name);
      } else {
        cookies[name] = value;
      }
    }

    if (cookies.isEmpty) {
      await clearSession();
    } else {
      await _secureStorage.write(
        key: _sessionCookieKey,
        value: cookies.entries
            .map((entry) => '${entry.key}=${entry.value}')
            .join('; '),
      );
    }
  }
}
