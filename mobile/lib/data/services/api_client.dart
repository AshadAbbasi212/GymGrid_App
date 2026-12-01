import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../../core/config/app_config.dart';
import '../models/common_models.dart';
import 'token_storage.dart';

/// Stateless HTTP service handling Bearer auth, automatic single-flight JWT refresh,
/// and structured API error parsing.
class ApiClient {
  ApiClient({
    required this._tokenStorage,
    http.Client? httpClient,
    String? initialBaseUrl,
    this.onSessionExpired,
  })  : _client = httpClient ?? http.Client(),
        _baseUrl = initialBaseUrl ?? AppConfig.defaultApiBaseUrl;

  final TokenStorage _tokenStorage;
  final http.Client _client;
  final void Function()? onSessionExpired;

  String _baseUrl;
  Future<bool>? _refreshInFlight;

  String get baseUrl => _baseUrl;

  void setBaseUrl(String raw) {
    final cleaned = raw.trim().replaceAll(RegExp(r'/+$'), '');
    if (cleaned.isEmpty) {
      _baseUrl = AppConfig.defaultApiBaseUrl;
      return;
    }
    _baseUrl = cleaned.endsWith('/api/v1') ? cleaned : '$cleaned/api/v1';
  }

  Uri _buildUri(String path, [Map<String, String?>? queryParameters]) {
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    final uri = Uri.parse('$_baseUrl$normalizedPath');
    if (queryParameters == null || queryParameters.isEmpty) {
      return uri;
    }
    final filtered = <String, String>{};
    queryParameters.forEach((key, value) {
      if (value != null && value.isNotEmpty) {
        filtered[key] = value;
      }
    });
    return filtered.isEmpty ? uri : uri.replace(queryParameters: filtered);
  }

  Future<Map<String, dynamic>> getJson(
    String path, {
    Map<String, String?>? query,
    bool authenticated = true,
  }) async {
    final res = await _send(
      method: 'GET',
      path: path,
      query: query,
      authenticated: authenticated,
    );
    return _decodeMap(res);
  }

  Future<Map<String, dynamic>?> getNullableJson(
    String path, {
    Map<String, String?>? query,
    bool authenticated = true,
  }) async {
    final res = await _send(
      method: 'GET',
      path: path,
      query: query,
      authenticated: authenticated,
    );
    if (res.bodyBytes.isEmpty) return null;
    final decoded = jsonDecode(utf8.decode(res.bodyBytes));
    if (decoded == null) return null;
    return decoded as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> postJson(
    String path, {
    Object? body,
    Map<String, String?>? query,
    bool authenticated = true,
  }) async {
    final res = await _send(
      method: 'POST',
      path: path,
      body: body,
      query: query,
      authenticated: authenticated,
    );
    return _decodeMap(res);
  }

  Future<Map<String, dynamic>> putJson(
    String path, {
    Object? body,
    Map<String, String?>? query,
    bool authenticated = true,
  }) async {
    final res = await _send(
      method: 'PUT',
      path: path,
      body: body,
      query: query,
      authenticated: authenticated,
    );
    return _decodeMap(res);
  }

  Future<Map<String, dynamic>> patchJson(
    String path, {
    Object? body,
    Map<String, String?>? query,
    bool authenticated = true,
  }) async {
    final res = await _send(
      method: 'PATCH',
      path: path,
      body: body,
      query: query,
      authenticated: authenticated,
    );
    return _decodeMap(res);
  }

  Future<Map<String, dynamic>> deleteJson(
    String path, {
    Map<String, String?>? query,
    bool authenticated = true,
  }) async {
    final res = await _send(
      method: 'DELETE',
      path: path,
      query: query,
      authenticated: authenticated,
    );
    return _decodeMap(res);
  }

  Future<Uint8List> getBytes(
    String path, {
    Map<String, String?>? query,
  }) async {
    final res = await _send(
      method: 'GET',
      path: path,
      query: query,
      authenticated: true,
    );
    return res.bodyBytes;
  }

  Future<http.Response> _send({
    required String method,
    required String path,
    Object? body,
    Map<String, String?>? query,
    bool authenticated = true,
    bool allowRetry = true,
  }) async {
    final uri = _buildUri(path, query);
    final headers = <String, String>{
      'Accept': 'application/json',
      if (body != null) 'Content-Type': 'application/json',
    };

    if (authenticated) {
      final token = await _tokenStorage.getAccessToken();
      if (token != null && token.isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
      }
    }

    final encodedBody = body != null ? jsonEncode(body) : null;
    late final http.Response response;
    try {
      response = await switch (method) {
        'GET' => _client.get(uri, headers: headers),
        'POST' => _client.post(uri, headers: headers, body: encodedBody),
        'PUT' => _client.put(uri, headers: headers, body: encodedBody),
        'PATCH' => _client.patch(uri, headers: headers, body: encodedBody),
        'DELETE' => _client.delete(uri, headers: headers),
        _ => throw ArgumentError('Unsupported HTTP method $method'),
      }
          .timeout(const Duration(seconds: 20));
    } catch (e) {
      throw ApiException(
        statusCode: 0,
        message: 'Unable to reach GymGrid server ($_baseUrl). Check your connection.',
        code: 'network_error',
      );
    }

    if (response.statusCode == 401 && authenticated && allowRetry && path != '/auth/refresh') {
      final refreshed = await _refreshAccessToken();
      if (refreshed) {
        return _send(
          method: method,
          path: path,
          body: body,
          query: query,
          authenticated: authenticated,
          allowRetry: false,
        );
      }
      await _tokenStorage.clearTokens();
      onSessionExpired?.call();
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw _parseError(response);
    }
    return response;
  }

  Future<bool> _refreshAccessToken() async {
    if (_refreshInFlight != null) {
      return _refreshInFlight!;
    }
    final completer = Completer<bool>();
    _refreshInFlight = completer.future;

    try {
      final refreshToken = await _tokenStorage.getRefreshToken();
      if (refreshToken == null || refreshToken.isEmpty) {
        completer.complete(false);
        return false;
      }
      final uri = _buildUri('/auth/refresh');
      final res = await _client
          .post(
            uri,
            headers: const {
              'Accept': 'application/json',
              'Content-Type': 'application/json',
            },
            body: jsonEncode({'refresh_token': refreshToken}),
          )
          .timeout(const Duration(seconds: 15));

      if (res.statusCode == 200) {
        final map = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
        await _tokenStorage.saveTokens(
          accessToken: map['access_token'] as String,
          refreshToken: map['refresh_token'] as String,
        );
        completer.complete(true);
        return true;
      }
      completer.complete(false);
      return false;
    } catch (_) {
      completer.complete(false);
      return false;
    } finally {
      _refreshInFlight = null;
    }
  }

  Map<String, dynamic> _decodeMap(http.Response response) {
    if (response.bodyBytes.isEmpty) return <String, dynamic>{};
    return jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
  }

  ApiException _parseError(http.Response response) {
    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is Map<String, dynamic>) {
        final code = decoded['code'] as String? ?? 'api_error';
        final errors = decoded['errors'] as List<dynamic>?;
        if (errors != null && errors.isNotEmpty) {
          final first = errors.first;
          if (first is Map<String, dynamic>) {
            final field = first['field'] as String?;
            final msg = first['message'] as String? ?? 'Validation error.';
            final formatted =
                (field != null && field.isNotEmpty && field != 'body') ? '$field: $msg' : msg;
            return ApiException(statusCode: response.statusCode, message: formatted, code: code);
          }
        }
        final detail = decoded['detail'];
        if (detail is String && detail.isNotEmpty) {
          return ApiException(statusCode: response.statusCode, message: detail, code: code);
        }
      }
    } catch (_) {
      // Fall through to generic status message.
    }
    return ApiException(
      statusCode: response.statusCode,
      message: 'Request failed (${response.statusCode}).',
    );
  }
}
