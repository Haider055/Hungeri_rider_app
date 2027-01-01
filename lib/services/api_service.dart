import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';
import '../utils/app_constants.dart';

class ApiException implements Exception {
  final String message;
  final int? statusCode;

  /// Decoded response body, e.g. 403 approval-gate details in body['data'].
  final dynamic body;
  ApiException(this.message, {this.statusCode, this.body});
  @override
  String toString() => 'ApiException($statusCode): $message';
}

class UnauthorizedException extends ApiException {
  UnauthorizedException()
    : super('Session expired. Please log in again.', statusCode: 401);
}

class NoInternetException extends ApiException {
  NoInternetException() : super('No internet connection.', statusCode: 0);
}

class ApiService {
  ApiService._();
  static final ApiService instance = ApiService._();

  final _storage = const FlutterSecureStorage();
  static const _timeout = Duration(seconds: 30);

  http.Client _createClient() {
    if (kDebugMode) {
      final httpClient = HttpClient()
        ..badCertificateCallback =
            (X509Certificate cert, String host, int port) => true;
      return IOClient(httpClient);
    }
    return http.Client();
  }

  Future<Map<String, String>> _buildHeaders({bool auth = true}) async {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    if (auth) {
      final token = await _storage.read(key: AppConstants.tokenKey);
      if (token != null && token.isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
      }
    }
    return headers;
  }

  Future<dynamic> get(String path, {bool auth = true}) async {
    final headers = await _buildHeaders(auth: auth);
    return _execute(
      () => _createClient()
          .get(Uri.parse('${AppConstants.baseUrl}$path'), headers: headers)
          .timeout(_timeout),
    );
  }

  Future<dynamic> post(
    String path,
    Map<String, dynamic> body, {
    bool auth = true,
  }) async {
    final headers = await _buildHeaders(auth: auth);
    return _execute(
      () => _createClient()
          .post(
            Uri.parse('${AppConstants.baseUrl}$path'),
            headers: headers,
            body: jsonEncode(body),
          )
          .timeout(_timeout),
    );
  }

  /// Sends one file as multipart. The server reads its type from the content.
  Future<dynamic> upload(
    String path,
    String field,
    String filePath, {
    Map<String, String> fields = const {},
  }) async {
    final headers = await _buildHeaders()
      ..remove('Content-Type');
    return _execute(() async {
      final request =
          http.MultipartRequest(
              'POST',
              Uri.parse('${AppConstants.baseUrl}$path'),
            )
            ..headers.addAll(headers)
            ..fields.addAll(fields)
            ..files.add(await http.MultipartFile.fromPath(field, filePath));
      final sent = await _createClient()
          .send(request)
          .timeout(const Duration(seconds: 90));
      return http.Response.fromStream(sent).timeout(_timeout);
    });
  }

  Future<dynamic> put(String path, Map<String, dynamic> body) async {
    final headers = await _buildHeaders();
    return _execute(
      () => _createClient()
          .put(
            Uri.parse('${AppConstants.baseUrl}$path'),
            headers: headers,
            body: jsonEncode(body),
          )
          .timeout(_timeout),
    );
  }

  Future<dynamic> patch(String path, [Map<String, dynamic>? body]) async {
    final headers = await _buildHeaders();
    return _execute(
      () => _createClient()
          .patch(
            Uri.parse('${AppConstants.baseUrl}$path'),
            headers: headers,
            body: body != null ? jsonEncode(body) : null,
          )
          .timeout(_timeout),
    );
  }

  Future<dynamic> delete(String path, [Map<String, dynamic>? body]) async {
    final headers = await _buildHeaders();
    return _execute(
      () => _createClient()
          .delete(
            Uri.parse('${AppConstants.baseUrl}$path'),
            headers: headers,
            body: body != null ? jsonEncode(body) : null,
          )
          .timeout(_timeout),
    );
  }

  Future<dynamic> _execute(Future<http.Response> Function() fn) async {
    try {
      final res = await fn();
      final body = res.body.isEmpty
          ? <String, dynamic>{}
          : jsonDecode(res.body);
      switch (res.statusCode) {
        case >= 200 && < 300:
          return body;
        case 401:
          throw UnauthorizedException();
        case 422:
          final errors = body['errors'] as Map<String, dynamic>?;
          final first = errors?.values.first;
          final msg = (first is List && first.isNotEmpty)
              ? first.first.toString()
              : body['message'] ?? 'Validation error';
          throw ApiException(msg, statusCode: 422, body: body);
        default:
          throw ApiException(
            body['message'] ?? 'Something went wrong',
            statusCode: res.statusCode,
            body: body,
          );
      }
    } on SocketException {
      throw NoInternetException();
    } on HandshakeException catch (e) {
      debugPrint('[API] SSL error: $e');
      throw ApiException('SSL error.', statusCode: 0);
    } on TimeoutException {
      throw ApiException(
        'The server took too long to answer. Please try again.',
        statusCode: 0,
      );
    } on FormatException {
      throw ApiException('Invalid server response.', statusCode: 0);
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ApiException(e.toString(), statusCode: 0);
    }
  }
}
