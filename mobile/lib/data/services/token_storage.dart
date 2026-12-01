import 'package:material_ui/material_ui.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Persists authentication tokens securely and non-sensitive user preferences locally.
abstract class KeyValueStore {
  Future<String?> readSecure(String key);
  Future<void> writeSecure(String key, String value);
  Future<void> deleteSecure(String key);
  Future<String?> readPref(String key);
  Future<void> writePref(String key, String value);
  Future<void> deletePref(String key);
}

class DeviceKeyValueStore implements KeyValueStore {
  DeviceKeyValueStore({FlutterSecureStorage? secureStorage})
      : _secureStorage = secureStorage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _secureStorage;

  @override
  Future<String?> readSecure(String key) => _secureStorage.read(key: key);

  @override
  Future<void> writeSecure(String key, String value) =>
      _secureStorage.write(key: key, value: value);

  @override
  Future<void> deleteSecure(String key) => _secureStorage.delete(key: key);

  @override
  Future<String?> readPref(String key) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(key);
  }

  @override
  Future<void> writePref(String key, String value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(key, value);
  }

  @override
  Future<void> deletePref(String key) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(key);
  }
}

class TokenStorage {
  TokenStorage({KeyValueStore? store}) : _store = store ?? DeviceKeyValueStore();

  final KeyValueStore _store;

  static const _accessKey = 'gymgrid_access_token';
  static const _refreshKey = 'gymgrid_refresh_token';
  static const _themeKey = 'gymgrid_theme_mode';
  static const _apiUrlKey = 'gymgrid_api_base_url';

  Future<String?> getAccessToken() => _store.readSecure(_accessKey);
  Future<String?> getRefreshToken() => _store.readSecure(_refreshKey);

  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    await _store.writeSecure(_accessKey, accessToken);
    await _store.writeSecure(_refreshKey, refreshToken);
  }

  Future<void> clearTokens() async {
    await _store.deleteSecure(_accessKey);
    await _store.deleteSecure(_refreshKey);
  }

  Future<ThemeMode> getThemeMode() async {
    final raw = await _store.readPref(_themeKey);
    return switch (raw) {
      'dark' => ThemeMode.dark,
      'light' => ThemeMode.light,
      _ => ThemeMode.system,
    };
  }

  Future<void> saveThemeMode(ThemeMode mode) {
    final value = switch (mode) {
      ThemeMode.dark => 'dark',
      ThemeMode.light => 'light',
      ThemeMode.system => 'system',
    };
    return _store.writePref(_themeKey, value);
  }

  Future<String?> getApiBaseUrlOverride() => _store.readPref(_apiUrlKey);

  Future<void> saveApiBaseUrlOverride(String? url) {
    final cleaned = url?.trim() ?? '';
    if (cleaned.isEmpty) {
      return _store.deletePref(_apiUrlKey);
    }
    return _store.writePref(_apiUrlKey, cleaned);
  }
}
