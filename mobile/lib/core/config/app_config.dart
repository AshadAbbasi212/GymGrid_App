import 'package:flutter/foundation.dart';

/// Application environment configuration and default API routing.
class AppConfig {
  AppConfig._();

  static const String _envApiUrl = String.fromEnvironment('API_BASE_URL');

  /// Default base URL including `/api/v1` prefix.
  /// Uses Android emulator host bridge `10.0.2.2` on Android and `127.0.0.1` elsewhere.
  static String get defaultApiBaseUrl {
    if (_envApiUrl.trim().isNotEmpty) {
      return _normalizeBaseUrl(_envApiUrl);
    }
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:8001/api/v1';
    }
    return 'http://127.0.0.1:8001/api/v1';
  }

  static String _normalizeBaseUrl(String raw) {
    final trimmed = raw.trim().replaceAll(RegExp(r'/+$'), '');
    if (trimmed.endsWith('/api/v1')) return trimmed;
    return '$trimmed/api/v1';
  }
}
