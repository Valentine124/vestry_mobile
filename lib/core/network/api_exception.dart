import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

class ApiException implements Exception {
  const ApiException({
    required this.message,
    this.code,
    this.statusCode,
    this.isOffline = false,
  });

  final String message;
  final String? code;
  final int? statusCode;
  final bool isOffline;

  bool get isUnauthorized => statusCode == 401;
  bool get isForbidden => statusCode == 403;
  bool get isConflict => statusCode == 409;
  bool get isValidation => statusCode == 400;

  factory ApiException.fromDio(DioException exception) {
    final response = exception.response;
    Object? data = response?.data;
    if (data is Uint8List) {
      try {
        data = jsonDecode(utf8.decode(data));
      } on FormatException {
        data = null;
      }
    } else if (data is List<int>) {
      try {
        data = jsonDecode(utf8.decode(data));
      } on FormatException {
        data = null;
      }
    } else if (data is String) {
      try {
        data = jsonDecode(data);
      } on FormatException {
        data = null;
      }
    }
    final error = data is Map ? data['error'] : null;
    final code = error is Map ? error['code']?.toString() : null;
    final message = error is Map ? error['message']?.toString() : null;
    final offline =
        exception.type == DioExceptionType.connectionError ||
        exception.type == DioExceptionType.connectionTimeout ||
        exception.type == DioExceptionType.receiveTimeout ||
        exception.type == DioExceptionType.sendTimeout;

    return ApiException(
      message:
          message ??
          (offline
              ? 'Could not reach Vestry. Check your connection and try again.'
              : 'Something went wrong. Please try again.'),
      code: code,
      statusCode: response?.statusCode,
      isOffline: offline,
    );
  }

  @override
  String toString() => message;
}
