import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api_client.dart';
import '../core/config.dart';
import '../core/neon_auth_client.dart';
import '../core/storage.dart';
import '../models/models.dart';
import '../services/file_share_service.dart';

final localStorageProvider = Provider<LocalStorage>((ref) => LocalStorage());

final apiClientProvider = Provider<ApiClient>((ref) {
  final storage = ref.watch(localStorageProvider);
  return ApiClient(storage: storage);
});

final neonAuthClientProvider = Provider<NeonAuthClient>(
  (ref) => NeonAuthClient(),
);

final fileShareServiceProvider = Provider<FileShareService>(
  (ref) => FileShareService(ref.watch(apiClientProvider)),
);

final themeModeProvider = NotifierProvider<ThemeModeNotifier, ThemeMode>(
  ThemeModeNotifier.new,
);

class ThemeModeNotifier extends Notifier<ThemeMode> {
  @override
  ThemeMode build() {
    _load();
    return ThemeMode.system;
  }

  Future<void> _load() async {
    final mode = await ref.read(localStorageProvider).readThemeMode();
    state = mode;
  }

  Future<void> setMode(ThemeMode mode) async {
    state = mode;
    await ref.read(localStorageProvider).writeThemeMode(mode);
  }
}

enum AuthStatus { loading, unauthenticated, authenticated }

class AuthState {
  const AuthState({
    required this.status,
    this.user,
    this.companies = const [],
    this.activeCompany,
    this.activeCompanyId,
    this.noCompany = false,
  });

  final AuthStatus status;
  final UserProfile? user;
  final List<CompanyListItem> companies;
  final CompanyProfile? activeCompany;
  final int? activeCompanyId;
  final bool noCompany;

  String get currencyCode => activeCompany?.currencyCode ?? 'INR';

  AuthState copyWith({
    AuthStatus? status,
    UserProfile? user,
    List<CompanyListItem>? companies,
    CompanyProfile? activeCompany,
    int? activeCompanyId,
    bool? noCompany,
    bool clearCompany = false,
  }) {
    return AuthState(
      status: status ?? this.status,
      user: user ?? this.user,
      companies: companies ?? this.companies,
      activeCompany: clearCompany
          ? null
          : (activeCompany ?? this.activeCompany),
      activeCompanyId: clearCompany
          ? null
          : (activeCompanyId ?? this.activeCompanyId),
      noCompany: noCompany ?? this.noCompany,
    );
  }
}

final authProvider = NotifierProvider<AuthNotifier, AuthState>(
  AuthNotifier.new,
);

class AuthNotifier extends Notifier<AuthState> {
  @override
  AuthState build() {
    final api = ref.read(apiClientProvider);
    api.onSessionExpired = () {
      state = const AuthState(status: AuthStatus.unauthenticated);
    };
    Future.microtask(bootstrap);
    return const AuthState(status: AuthStatus.loading);
  }

  ApiClient get _api => ref.read(apiClientProvider);
  NeonAuthClient get _neon => ref.read(neonAuthClientProvider);
  LocalStorage get _storage => ref.read(localStorageProvider);

  Future<void> bootstrap() async {
    try {
      final (access, refresh) = await _storage.readTokens();
      if (access == null || access.isEmpty) {
        state = const AuthState(status: AuthStatus.unauthenticated);
        return;
      }
      _api.setSessionTokens(accessToken: access, refreshToken: refresh);
      final savedCompanyId = await _storage.readActiveCompanyId();
      _api.setActiveCompanyId(savedCompanyId);
      await _hydrateSession();
    } catch (_) {
      await _storage.clearTokens();
      _api.setSessionTokens(accessToken: null, refreshToken: null);
      _api.setActiveCompanyId(null);
      state = const AuthState(status: AuthStatus.unauthenticated);
    }
  }

  Future<void> _hydrateSession() async {
    final meJson = await _api.get('/auth/me', skipCompanyHeader: true);
    final user = UserProfile.fromJson(meJson as Map<String, dynamic>);

    final listRaw =
        await _api.get('/company/companies', skipCompanyHeader: true)
            as List<dynamic>;
    final companies = listRaw
        .whereType<Map<String, dynamic>>()
        .map(CompanyListItem.fromJson)
        .toList();

    int? activeId = _api.activeCompanyId ?? user.activeCompanyId;
    if (companies.isNotEmpty &&
        (activeId == null || !companies.any((c) => c.id == activeId))) {
      activeId = companies.first.id;
    }
    _api.setActiveCompanyId(activeId);
    await _storage.writeActiveCompanyId(activeId);

    CompanyProfile? profile;
    bool noCompany = companies.isEmpty;
    if (!noCompany) {
      try {
        final compJson = await _api.get('/company/');
        profile = CompanyProfile.fromJson(compJson as Map<String, dynamic>);
      } on DioException catch (e) {
        if (e.response?.statusCode == 409) {
          noCompany = true;
        } else {
          rethrow;
        }
      }
    }

    state = AuthState(
      status: AuthStatus.authenticated,
      user: user,
      companies: companies,
      activeCompany: profile,
      activeCompanyId: activeId,
      noCompany: noCompany,
    );
  }

  Future<void> _saveTokenPairAndHydrate(Map<String, dynamic> tokens) async {
    final access = tokens['access_token'] as String;
    final refresh = (tokens['refresh_token'] as String?) ?? '';
    await _storage.writeTokens(accessToken: access, refreshToken: refresh);
    _api.setSessionTokens(accessToken: access, refreshToken: refresh);
    await _hydrateSession();
  }

  Future<void> signInWithPassword({
    required String email,
    required String password,
  }) async {
    try {
      final tokens = await _api.post(
        '/auth/login',
        data: {'email': email.trim(), 'password': password},
        skipAuth: true,
        skipCompanyHeader: true,
      );
      await _saveTokenPairAndHydrate(tokens as Map<String, dynamic>);
    } on DioException catch (e) {
      if (AppConfig.isNeonAuthEnabled && e.response?.statusCode == 401) {
        final neonJwt = await _neon.signInWithEmail(
          email: email,
          password: password,
        );
        final tokens = await _api.post(
          '/auth/neon/exchange',
          data: {'token': neonJwt},
          skipAuth: true,
          skipCompanyHeader: true,
        );
        await _saveTokenPairAndHydrate(tokens as Map<String, dynamic>);
        return;
      }
      throw Exception(extractApiError(e, 'Unable to sign in'));
    }
  }

  Future<NeonSignUpOutcome> signUpWithNeon({
    required String name,
    required String email,
    required String password,
  }) async {
    final outcome = await _neon.signUpWithEmail(
      name: name,
      email: email,
      password: password,
    );
    if (!outcome.requiresVerification && outcome.jwtToken != null) {
      final tokens = await _api.post(
        '/auth/neon/exchange',
        data: {'token': outcome.jwtToken},
        skipAuth: true,
        skipCompanyHeader: true,
      );
      await _saveTokenPairAndHydrate(tokens as Map<String, dynamic>);
    }
    return outcome;
  }

  Future<void> verifyOtpAndSignIn({
    required String email,
    required String otp,
  }) async {
    final neonJwt = await _neon.verifyEmailOtp(email: email, otp: otp);
    final tokens = await _api.post(
      '/auth/neon/exchange',
      data: {'token': neonJwt},
      skipAuth: true,
      skipCompanyHeader: true,
    );
    await _saveTokenPairAndHydrate(tokens as Map<String, dynamic>);
  }

  Future<void> signInWithGoogle() async {
    final neonJwt = await _neon.signInWithGoogle();
    final tokens = await _api.post(
      '/auth/neon/exchange',
      data: {'token': neonJwt},
      skipAuth: true,
      skipCompanyHeader: true,
    );
    await _saveTokenPairAndHydrate(tokens as Map<String, dynamic>);
  }

  Future<void> selectCompany(int companyId) async {
    await _api.post('/company/select/$companyId', skipCompanyHeader: true);
    _api.setActiveCompanyId(companyId);
    await _storage.writeActiveCompanyId(companyId);
    await _hydrateSession();
  }

  Future<void> refreshCompanyAndUser() async {
    await _hydrateSession();
  }

  Future<void> logout() async {
    try {
      await _api.post('/auth/logout', skipCompanyHeader: true);
    } catch (_) {
      // Clear local session regardless of network reachability.
    }
    await _storage.clearTokens();
    await _storage.writeActiveCompanyId(null);
    _api.setSessionTokens(accessToken: null, refreshToken: null);
    _api.setActiveCompanyId(null);
    state = const AuthState(status: AuthStatus.unauthenticated);
  }
}

final financialYearsProvider = FutureProvider<List<FinancialYear>>((ref) async {
  final auth = ref.watch(authProvider);
  if (auth.status != AuthStatus.authenticated || auth.noCompany) {
    return const [];
  }
  final api = ref.read(apiClientProvider);
  final raw = await api.get('/financial-years/') as List<dynamic>;
  return raw
      .whereType<Map<String, dynamic>>()
      .map(FinancialYear.fromJson)
      .toList();
});

final dashboardProvider = FutureProvider.family<DashboardMetrics, int?>((
  ref,
  fyId,
) async {
  final api = ref.read(apiClientProvider);
  final raw = await api.get(
    '/dashboard/metrics',
    query: fyId != null ? {'financial_year_id': fyId} : null,
  );
  return DashboardMetrics.fromJson(raw as Map<String, dynamic>);
});
