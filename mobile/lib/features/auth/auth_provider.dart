import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/app_preferences.dart';
import '../../core/config/connection_manager.dart';
import '../../core/models/domain_models.dart';
import '../../core/network/api_client.dart';
import '../../core/network/token_storage.dart';
import '../../core/sync/sync_engine.dart';

enum AuthStatus {
  initializing,
  authenticated,
  unauthenticated,
}

class AuthState {
  const AuthState({
    required this.status,
    this.user,
    this.isLoading = false,
    this.errorKey,
  });

  final AuthStatus status;
  final UserModel? user;
  final bool isLoading;
  final String? errorKey; // 'invalid_credentials' | 'network_error'

  bool get isAuthenticated => status == AuthStatus.authenticated && user != null;

  AuthState copyWith({
    AuthStatus? status,
    UserModel? user,
    bool clearUser = false,
    bool? isLoading,
    String? errorKey,
    bool clearError = false,
  }) {
    return AuthState(
      status: status ?? this.status,
      user: clearUser ? null : (user ?? this.user),
      isLoading: isLoading ?? this.isLoading,
      errorKey: clearError ? null : (errorKey ?? this.errorKey),
    );
  }
}

class AuthNotifier extends StateNotifier<AuthState> {
  AuthNotifier(this._ref) : super(const AuthState(status: AuthStatus.initializing)) {
    _ref.read(apiClientProvider).setSessionExpiredCallback(() {
      logout();
    });
    unawaited(restoreSession());
  }

  final Ref _ref;

  Future<void> restoreSession() async {
    final storage = _ref.read(tokenStorageProvider);
    final access = await storage.getAccessToken();
    final cachedUser = await storage.getCachedUser();

    if (access != null && access.isNotEmpty && cachedUser != null) {
      // Immediate offline-first authentication so field engineers can open app with zero Wi-Fi!
      state = AuthState(status: AuthStatus.authenticated, user: cachedUser);
      // Background endpoint probe + profile refresh + auto-sync
      unawaited(_backgroundRefreshProfile());
    } else {
      state = const AuthState(status: AuthStatus.unauthenticated);
      unawaited(_ref.read(connectionManagerProvider.notifier).resolveActiveEndpoint());
    }
  }

  Future<void> _backgroundRefreshProfile() async {
    final mode = await _ref
        .read(connectionManagerProvider.notifier)
        .resolveActiveEndpoint();
    if (mode == ConnectionMode.lan || mode == ConnectionMode.remote) {
      try {
        final resp = await _ref
            .read(apiClientProvider)
            .dio
            .get<Map<String, dynamic>>('/auth/me/');
        if (resp.data != null) {
          final freshUser = UserModel.fromJson(resp.data!);
          await _ref.read(tokenStorageProvider).saveCachedUser(freshUser);
          if (mounted) {
            state = state.copyWith(user: freshUser);
          }
        }
      } catch (_) {
        // Keep cached user seamlessly on transient failure
      }
      unawaited(_ref.read(syncEngineProvider.notifier).syncNow());
    }
  }

  Future<bool> login({
    required String username,
    required String password,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final mode = await _ref
          .read(connectionManagerProvider.notifier)
          .resolveActiveEndpoint();
      if (mode == ConnectionMode.offline) {
        state = state.copyWith(
          isLoading: false,
          errorKey: 'network_error',
        );
        return false;
      }

      final resp = await _ref.read(apiClientProvider).dio.post<Map<String, dynamic>>(
        '/auth/login/',
        data: {
          'username': username.trim(),
          'password': password,
        },
      );

      final data = resp.data ?? {};
      final access = data['access']?.toString() ?? '';
      final refresh = data['refresh']?.toString() ?? '';
      final userMap = data['user'] as Map<String, dynamic>?;

      if (access.isEmpty || userMap == null) {
        state = state.copyWith(
          isLoading: false,
          errorKey: 'invalid_credentials',
        );
        return false;
      }

      final user = UserModel.fromJson(userMap);
      final storage = _ref.read(tokenStorageProvider);
      await storage.saveTokens(accessToken: access, refreshToken: refresh);
      await storage.saveCachedUser(user);

      // Sync UI locale with user's preferred_language if desired
      if (user.preferredLanguage == 'ar' || user.preferredLanguage == 'en') {
        unawaited(
          _ref
              .read(appPreferencesProvider.notifier)
              .setLocale(Locale(user.preferredLanguage)),
        );
      }

      state = AuthState(
        status: AuthStatus.authenticated,
        user: user,
        isLoading: false,
      );
      unawaited(_ref.read(syncEngineProvider.notifier).syncNow());
      return true;
    } on DioException catch (e) {
      final code = e.response?.statusCode;
      state = state.copyWith(
        isLoading: false,
        errorKey: (code == 400 || code == 401)
            ? 'invalid_credentials'
            : 'network_error',
      );
      return false;
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        errorKey: 'network_error',
      );
      return false;
    }
  }

  Future<void> updatePreferredLanguage(String langCode) async {
    await _ref.read(appPreferencesProvider.notifier).setLocale(Locale(langCode));
    if (state.isAuthenticated && _ref.read(connectionManagerProvider).isOnline) {
      try {
        final resp = await _ref
            .read(apiClientProvider)
            .dio
            .patch<Map<String, dynamic>>(
          '/auth/me/',
          data: {'preferred_language': langCode},
        );
        if (resp.data != null) {
          final updated = UserModel.fromJson(resp.data!);
          await _ref.read(tokenStorageProvider).saveCachedUser(updated);
          state = state.copyWith(user: updated);
        }
      } catch (_) {
        // Local preference already persisted
      }
    }
  }

  Future<void> logout() async {
    await _ref.read(tokenStorageProvider).clearAll();
    state = const AuthState(status: AuthStatus.unauthenticated);
  }
}

final authProvider = StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  return AuthNotifier(ref);
});
