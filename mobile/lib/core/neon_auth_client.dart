import 'package:dio/dio.dart';
import 'package:flutter_web_auth_2/flutter_web_auth_2.dart';

import 'config.dart';

class NeonSignUpOutcome {
  const NeonSignUpOutcome({
    this.jwtToken,
    required this.requiresVerification,
    required this.email,
  });

  final String? jwtToken;
  final bool requiresVerification;
  final String email;
}

/// Direct Neon Managed Better Auth client for native mobile sign-in, sign-up, OTP, and Google OAuth.
class NeonAuthClient {
  NeonAuthClient({Dio? dio})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              baseUrl: AppConfig.neonAuthBaseUrl,
              connectTimeout: const Duration(seconds: 30),
              receiveTimeout: const Duration(seconds: 30),
              headers: const {
                'Accept': 'application/json',
                'Content-Type': 'application/json',
                'Origin': AppConfig.appOrigin,
              },
              validateStatus: (status) => status != null && status < 600,
            ),
          );

  final Dio _dio;

  String _cookieHeader(Map<String, String> cookies) {
    return cookies.entries.map((e) => '${e.key}=${e.value}').join('; ');
  }

  void _captureCookies(Headers headers, Map<String, String> cookies) {
    final setCookies = headers['set-cookie'] ?? const <String>[];
    for (final raw in setCookies) {
      final firstPart = raw.split(';').first.trim();
      final eq = firstPart.indexOf('=');
      if (eq > 0) {
        final name = firstPart.substring(0, eq).trim();
        final value = firstPart.substring(eq + 1).trim();
        if (value.isNotEmpty) {
          cookies[name] = value;
        }
      }
    }
  }

  String _extractError(dynamic body, String fallback) {
    if (body is Map) {
      final msg = body['message'] ?? body['error'] ?? body['detail'];
      if (msg is String && msg.trim().isNotEmpty) return msg.trim();
    }
    return fallback;
  }

  Future<String> _fetchSessionJwt(Map<String, String> cookies) async {
    final res = await _dio.get<dynamic>(
      '/get-session',
      options: Options(
        headers: cookies.isNotEmpty ? {'Cookie': _cookieHeader(cookies)} : null,
      ),
    );
    if ((res.statusCode ?? 500) >= 400) {
      throw Exception(
        _extractError(res.data, 'Unable to fetch Neon Auth session.'),
      );
    }
    final jwt = res.headers.value('set-auth-jwt')?.trim();
    if (jwt != null && jwt.isNotEmpty) {
      return jwt;
    }
    final data = res.data;
    if (data is Map &&
        data['session'] is Map &&
        data['session']['token'] is String) {
      final tok = (data['session']['token'] as String).trim();
      if (tok.split('.').length == 3) {
        return tok;
      }
    }
    throw Exception('Neon Auth session did not return a verification JWT.');
  }

  Future<String> signInWithEmail({
    required String email,
    required String password,
  }) async {
    final cookies = <String, String>{};
    final res = await _dio.post<dynamic>(
      '/sign-in/email',
      data: {'email': email.trim(), 'password': password},
    );
    _captureCookies(res.headers, cookies);
    if ((res.statusCode ?? 500) >= 400) {
      throw Exception(_extractError(res.data, 'Invalid email or password.'));
    }
    final inlineJwt = res.headers.value('set-auth-jwt')?.trim();
    if (inlineJwt != null && inlineJwt.isNotEmpty) {
      return inlineJwt;
    }
    return _fetchSessionJwt(cookies);
  }

  Future<NeonSignUpOutcome> signUpWithEmail({
    required String name,
    required String email,
    required String password,
  }) async {
    final cookies = <String, String>{};
    final res = await _dio.post<dynamic>(
      '/sign-up/email',
      data: {'name': name.trim(), 'email': email.trim(), 'password': password},
    );
    _captureCookies(res.headers, cookies);
    if ((res.statusCode ?? 500) >= 400) {
      throw Exception(
        _extractError(res.data, 'Unable to create your account.'),
      );
    }
    final inlineJwt = res.headers.value('set-auth-jwt')?.trim();
    if (inlineJwt != null && inlineJwt.isNotEmpty) {
      return NeonSignUpOutcome(
        jwtToken: inlineJwt,
        requiresVerification: false,
        email: email.trim(),
      );
    }
    final body = res.data;
    final userVerified = body is Map && body['user'] is Map
        ? body['user']['emailVerified'] == true
        : false;
    if (!userVerified && cookies.isEmpty) {
      return NeonSignUpOutcome(
        jwtToken: null,
        requiresVerification: true,
        email: email.trim(),
      );
    }
    final jwt = await _fetchSessionJwt(cookies);
    return NeonSignUpOutcome(
      jwtToken: jwt,
      requiresVerification: false,
      email: email.trim(),
    );
  }

  Future<String> verifyEmailOtp({
    required String email,
    required String otp,
  }) async {
    final cookies = <String, String>{};
    final res = await _dio.post<dynamic>(
      '/email-otp/verify-email',
      data: {'email': email.trim(), 'otp': otp.trim()},
    );
    _captureCookies(res.headers, cookies);
    if ((res.statusCode ?? 500) >= 400) {
      throw Exception(
        _extractError(res.data, 'Invalid or expired verification code.'),
      );
    }
    final inlineJwt = res.headers.value('set-auth-jwt')?.trim();
    if (inlineJwt != null && inlineJwt.isNotEmpty) {
      return inlineJwt;
    }
    return _fetchSessionJwt(cookies);
  }

  Future<void> resendVerificationOtp(String email) async {
    final res = await _dio.post<dynamic>(
      '/email-otp/send-verification-otp',
      data: {'email': email.trim(), 'type': 'email-verification'},
    );
    if ((res.statusCode ?? 500) >= 400) {
      throw Exception(
        _extractError(res.data, 'Unable to resend verification code.'),
      );
    }
  }

  /// Launches OS ASWebAuthenticationSession (iOS) / Chrome Custom Tabs (Android)
  /// to sign in with Google via Neon Auth and returns the minted Neon JWT.
  Future<String> signInWithGoogle() async {
    final resultUrl = await FlutterWebAuth2.authenticate(
      url: '${AppConfig.appOrigin}/login?mobile_oauth=start',
      callbackUrlScheme: 'qiltmobile',
    );
    final uri = Uri.parse(resultUrl);
    final fragmentParams = Uri.splitQueryString(uri.fragment);
    final token =
        fragmentParams['neon_token'] ?? uri.queryParameters['neon_token'];
    if (token == null || token.trim().isEmpty) {
      throw Exception('Google sign-in did not return a verification token.');
    }
    return token.trim();
  }
}
