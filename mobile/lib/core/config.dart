/// Runtime configuration for Q.I.L.T Mobile (iOS & Android).
///
/// Values can be overridden at build time with `--dart-define`:
///   --dart-define=API_BASE_URL=https://qiltb-api.onrender.com/api
///   --dart-define=APP_ORIGIN=https://q-i-l-t.vercel.app
///   --dart-define=NEON_AUTH_URL=https://.../neondb/auth
class AppConfig {
  AppConfig._();

  static const String appName = 'Q.I.L.T';

  static const String _rawApiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://qiltb-api.onrender.com/api',
  );

  static const String appOrigin = String.fromEnvironment(
    'APP_ORIGIN',
    defaultValue: 'https://q-i-l-t.vercel.app',
  );

  static const String neonAuthBaseUrl = String.fromEnvironment(
    'NEON_AUTH_URL',
    defaultValue:
        'https://ep-round-butterfly-bi55ua2k.neonauth.c-5.ap-southeast-1.aws.neon.tech/neondb/auth',
  );

  static String get apiBaseUrl => normalizeApiBaseUrl(_rawApiBaseUrl);

  static bool get isNeonAuthEnabled => neonAuthBaseUrl.trim().isNotEmpty;

  /// Normalizes an API base URL so bare origins automatically target `/api`.
  static String normalizeApiBaseUrl(String raw) {
    final trimmed = raw.trim().replaceAll(RegExp(r'/+$'), '');
    if (trimmed.isEmpty) {
      return 'https://qiltb-api.onrender.com/api';
    }
    final uri = Uri.tryParse(trimmed);
    if (uri != null &&
        uri.hasScheme &&
        (uri.path.isEmpty || uri.path == '/')) {
      return '$trimmed/api';
    }
    return trimmed;
  }
}
