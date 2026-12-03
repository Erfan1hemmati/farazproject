import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_constants.dart';
import '../../core/network/api_client.dart';
import '../../core/storage/local_store.dart';
import '../data/auth_repository.dart';
import '../data/catalog_repository.dart';
import '../models/models.dart';

/// Overridden in `main()` after async bootstrap.
final localStoreProvider =
    Provider<LocalStore>((ref) => throw UnimplementedError());
final tokenStoreProvider =
    Provider<TokenStore>((ref) => throw UnimplementedError());
final apiClientProvider = Provider<ApiClient>((ref) {
  final client = ApiClient(ref.watch(tokenStoreProvider));
  return client;
});

final authRepositoryProvider = Provider<AuthRepository>((ref) => AuthRepository(
    ref.watch(apiClientProvider), ref.watch(tokenStoreProvider)));

final catalogRepositoryProvider = Provider<CatalogRepository>(
    (ref) => CatalogRepository(ref.watch(apiClientProvider)));

// ------------------------------------------------------------------ THEME
class ThemeController extends Notifier<ThemeMode> {
  @override
  ThemeMode build() {
    final stored = ref.watch(localStoreProvider).themeMode;
    return switch (stored) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
  }

  Future<void> setMode(ThemeMode mode) async {
    state = mode;
    await ref.read(localStoreProvider).setThemeMode(mode.name);
  }
}

final themeControllerProvider =
    NotifierProvider<ThemeController, ThemeMode>(ThemeController.new);

// ------------------------------------------------------------- ONBOARDING
class OnboardingController extends Notifier<bool> {
  @override
  bool build() => ref.watch(localStoreProvider).onboardingComplete;

  Future<void> complete() async {
    state = true;
    await ref.read(localStoreProvider).setOnboardingComplete(true);
  }
}

final onboardingControllerProvider =
    NotifierProvider<OnboardingController, bool>(OnboardingController.new);

// ------------------------------------------------------------------ AUTH
enum AuthStatus { loading, authenticated, unauthenticated }

class AuthState {
  const AuthState({this.status = AuthStatus.loading, this.user, this.error});
  final AuthStatus status;
  final UserModel? user;
  final String? error;

  bool get isAuthenticated =>
      status == AuthStatus.authenticated && user != null;

  AuthState copyWith(
          {AuthStatus? status,
          UserModel? user,
          String? error,
          bool clearError = false}) =>
      AuthState(
        status: status ?? this.status,
        user: user ?? this.user,
        error: clearError ? null : (error ?? this.error),
      );
}

class AuthController extends Notifier<AuthState> {
  late final AuthRepository _repo;
  late final TokenStore _tokens;

  @override
  AuthState build() {
    _repo = ref.watch(authRepositoryProvider);
    _tokens = ref.watch(tokenStoreProvider);
    ref.watch(apiClientProvider).onAuthExpired = _handleExpired;
    Future.microtask(_restore);
    return const AuthState(status: AuthStatus.loading);
  }

  Future<void> _restore() async {
    if (!_tokens.hasSession) {
      state = const AuthState(status: AuthStatus.unauthenticated);
      return;
    }
    try {
      final user = await _repo.me();
      state = AuthState(status: AuthStatus.authenticated, user: user);
    } catch (_) {
      await _tokens.clear();
      state = const AuthState(status: AuthStatus.unauthenticated);
    }
  }

  void _handleExpired() {
    _tokens.clear();
    state = const AuthState(
        status: AuthStatus.unauthenticated, error: 'نشست شما منقضی شده است.');
  }

  Future<void> refreshUser() async {
    try {
      final user = await _repo.me();
      state = state.copyWith(
          status: AuthStatus.authenticated, user: user, clearError: true);
    } catch (_) {}
  }

  Future<void> logout() async {
    await _repo.logout();
    state = const AuthState(status: AuthStatus.unauthenticated);
  }

  /// Restores a verified session (called after OTP verification).
  void setSession(UserModel user) {
    state = AuthState(status: AuthStatus.authenticated, user: user);
  }
}

final authControllerProvider =
    NotifierProvider<AuthController, AuthState>(AuthController.new);

/// Convenience: current user (nullable).
final currentUserProvider = Provider<UserModel?>((ref) {
  return ref.watch(authControllerProvider).user;
});

class CityController extends Notifier<String> {
  @override
  String build() {
    final stored = ref.watch(localStoreProvider).city;
    return AppConstants.alborzCities.contains(stored) ? stored : 'کرج';
  }

  Future<void> setCity(String city) async {
    state = city;
    await ref.read(localStoreProvider).setCity(city);
  }
}

final selectedCityProvider =
    NotifierProvider<CityController, String>(CityController.new);
