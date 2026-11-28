import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/app_constants.dart';
import '../config/connection_manager.dart';
import 'token_storage.dart';

typedef SessionExpiredCallback = void Function();
typedef TokenRefreshedCallback = void Function();

/// Centralized Dio HTTP client featuring:
/// 1. Dynamic Base URL from Smart Dual-URL ConnectionManager (LAN / Tailscale Remote).
/// 2. JWT Bearer injection + concurrency-safe automatic refresh on 401.
/// 3. Transparent LAN -> Remote Auto-Failover retry when leaving factory Wi-Fi.
class ApiClient {
  ApiClient({
    required ConnectionManager connectionManager,
    required TokenStorage tokenStorage,
    SessionExpiredCallback? onSessionExpired,
  })  : _connectionManager = connectionManager,
        _tokenStorage = tokenStorage,
        _onSessionExpired = onSessionExpired {
    _dio = Dio(
      BaseOptions(
        connectTimeout: AppConstants.apiConnectTimeout,
        receiveTimeout: AppConstants.apiReceiveTimeout,
        sendTimeout: AppConstants.apiReceiveTimeout,
        headers: const {
          'Accept': 'application/json',
        },
      ),
    );
    _dio.interceptors.add(_buildInterceptor());
  }

  final ConnectionManager _connectionManager;
  final TokenStorage _tokenStorage;
  SessionExpiredCallback? _onSessionExpired;
  TokenRefreshedCallback? _onTokenRefreshed;
  late final Dio _dio;
  Completer<String?>? _refreshCompleter;

  Dio get dio => _dio;

  void setSessionExpiredCallback(SessionExpiredCallback? cb) {
    _onSessionExpired = cb;
  }

  void setTokenRefreshedCallback(TokenRefreshedCallback? cb) {
    _onTokenRefreshed = cb;
  }

  String _apiBaseUrl() {
    final base = _connectionManager.currentStatus.effectiveBaseUrl;
    return '$base/api/v1';
  }

  /// Resolves relative media URLs or rewrites /media/ host to currently active LAN/Remote URL.
  String resolveMediaUrl(String? rawUrl) {
    if (rawUrl == null || rawUrl.isEmpty) return '';
    final base = _connectionManager.currentStatus.effectiveBaseUrl;
    if (rawUrl.startsWith('http://') || rawUrl.startsWith('https://')) {
      final uri = Uri.tryParse(rawUrl);
      if (uri != null && uri.path.startsWith('/media/') && base.isNotEmpty) {
        return '$base${uri.path}${uri.hasQuery ? '?${uri.query}' : ''}';
      }
      return rawUrl;
    }
    if (rawUrl.startsWith('/')) return '$base$rawUrl';
    return '$base/$rawUrl';
  }

  InterceptorsWrapper _buildInterceptor() {
    return InterceptorsWrapper(
      onRequest: (options, handler) async {
        // Resolve endpoint first if never checked yet or currently marked offline
        final mode = _connectionManager.currentStatus.mode;
        if (mode == ConnectionMode.checking || mode == ConnectionMode.offline) {
          await _connectionManager.resolveActiveEndpoint();
        }
        options.baseUrl = _apiBaseUrl();

        final isAuthPath = options.path.contains('/auth/login/') ||
            options.path.contains('/auth/refresh/') ||
            options.path.contains('/health/');
        if (!isAuthPath) {
          final access = await _tokenStorage.getAccessToken();
          if (access != null && access.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $access';
          }
        }
        handler.next(options);
      },
      onError: (err, handler) async {
        final req = err.requestOptions;

        // 1. Transparent LAN -> Tailscale Remote Auto-Failover
        final isNetworkFailure = err.type == DioExceptionType.connectionTimeout ||
            err.type == DioExceptionType.connectionError ||
            err.type == DioExceptionType.receiveTimeout ||
            err.type == DioExceptionType.sendTimeout;

        final currentMode = _connectionManager.currentStatus.mode;
        if (isNetworkFailure &&
            req.extra['retried_failover'] != true &&
            (currentMode == ConnectionMode.lan ||
                currentMode == ConnectionMode.offline)) {
          final switched = await _connectionManager.failoverToRemote();
          if (switched) {
            final retryOptions = req.copyWith(
              baseUrl: _apiBaseUrl(),
              extra: {...req.extra, 'retried_failover': true},
            );
            // Note: FormData cannot be re-sent if already finalized; callers handle photo retry via SyncQueue
            if (retryOptions.data is! FormData) {
              try {
                final response = await _dio.fetch(retryOptions);
                return handler.resolve(response);
              } on DioException catch (retryErr) {
                return handler.next(retryErr);
              }
            }
          }
        }

        if (isNetworkFailure &&
            _connectionManager.currentStatus.mode == ConnectionMode.remote) {
          _connectionManager.markOffline();
        }

        // 2. JWT Auto-Refresh on 401 Unauthorized
        final statusCode = err.response?.statusCode;
        final isAuthPath = req.path.contains('/auth/login/') ||
            req.path.contains('/auth/refresh/');
        if (statusCode == 401 &&
            !isAuthPath &&
            req.extra['retried_auth'] != true) {
          final newAccess = await _refreshAccessToken();
          if (newAccess != null && newAccess.isNotEmpty) {
            final retryOptions = req.copyWith(
              baseUrl: _apiBaseUrl(),
              headers: {
                ...req.headers,
                'Authorization': 'Bearer $newAccess',
              },
              extra: {...req.extra, 'retried_auth': true},
            );
            if (retryOptions.data is! FormData) {
              try {
                final response = await _dio.fetch(retryOptions);
                return handler.resolve(response);
              } on DioException catch (retryErr) {
                return handler.next(retryErr);
              }
            }
          } else {
            _onSessionExpired?.call();
          }
        }

        handler.next(err);
      },
    );
  }

  Future<String?> _refreshAccessToken() async {
    if (_refreshCompleter != null) {
      return _refreshCompleter!.future;
    }

    _refreshCompleter = Completer<String?>();
    try {
      final refresh = await _tokenStorage.getRefreshToken();
      if (refresh == null || refresh.isEmpty) {
        _refreshCompleter!.complete(null);
        return null;
      }

      final refreshDio = Dio(
        BaseOptions(
          baseUrl: _apiBaseUrl(),
          connectTimeout: AppConstants.apiConnectTimeout,
          receiveTimeout: AppConstants.apiReceiveTimeout,
        ),
      );
      final resp = await refreshDio.post<Map<String, dynamic>>(
        '/auth/refresh/',
        data: {'refresh': refresh},
      );
      final newAccess = resp.data?['access']?.toString();
      final newRefresh = resp.data?['refresh']?.toString() ?? refresh;
      if (newAccess != null && newAccess.isNotEmpty) {
        await _tokenStorage.saveTokens(
          accessToken: newAccess,
          refreshToken: newRefresh,
        );
        _onTokenRefreshed?.call();
        _refreshCompleter!.complete(newAccess);
        return newAccess;
      }
      _refreshCompleter!.complete(null);
      return null;
    } catch (_) {
      _refreshCompleter!.complete(null);
      return null;
    } finally {
      _refreshCompleter = null;
    }
  }
}

final apiClientProvider = Provider<ApiClient>((ref) {
  final connManager = ref.read(connectionManagerProvider.notifier);
  final tokenStorage = ref.read(tokenStorageProvider);
  return ApiClient(
    connectionManager: connManager,
    tokenStorage: tokenStorage,
  );
});
