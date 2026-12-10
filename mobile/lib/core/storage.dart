import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Persists sensitive auth tokens in OS Keychain / Android Keystore and UI prefs separately.
class LocalStorage {
  LocalStorage({FlutterSecureStorage? secureStorage})
    : _secure =
          secureStorage ??
          const FlutterSecureStorage(
            iOptions: IOSOptions(
              accessibility: KeychainAccessibility.first_unlock,
            ),
          );

  static const _accessKey = 'qilt_access_token';
  static const _refreshKey = 'qilt_refresh_token';
  static const _companyKey = 'qilt_active_company_id';
  static const _themeKey = 'qilt_theme_mode';

  final FlutterSecureStorage _secure;

  Future<(String?, String?)> readTokens() async {
    final access = await _secure.read(key: _accessKey);
    final refresh = await _secure.read(key: _refreshKey);
    return (access, refresh);
  }

  Future<void> writeTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    await _secure.write(key: _accessKey, value: accessToken);
    await _secure.write(key: _refreshKey, value: refreshToken);
  }

  Future<void> clearTokens() async {
    await _secure.delete(key: _accessKey);
    await _secure.delete(key: _refreshKey);
  }

  Future<int?> readActiveCompanyId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_companyKey);
  }

  Future<void> writeActiveCompanyId(int? companyId) async {
    final prefs = await SharedPreferences.getInstance();
    if (companyId == null) {
      await prefs.remove(_companyKey);
    } else {
      await prefs.setInt(_companyKey, companyId);
    }
  }

  Future<ThemeMode> readThemeMode() async {
    final prefs = await SharedPreferences.getInstance();
    return switch (prefs.getString(_themeKey)) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
  }

  Future<void> writeThemeMode(ThemeMode mode) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    };
    await prefs.setString(_themeKey, raw);
  }
}
