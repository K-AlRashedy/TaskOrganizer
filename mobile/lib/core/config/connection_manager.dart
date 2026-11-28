import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_constants.dart';
import 'app_preferences.dart';

enum ConnectionMode {
  lan,
  remote,
  offline,
  checking,
}

class EndpointPingResult {
  const EndpointPingResult({
    required this.url,
    required this.reachable,
    this.latencyMs,
    this.serverVersion,
    this.errorMessage,
  });

  final String url;
  final bool reachable;
  final int? latencyMs;
  final String? serverVersion;
  final String? errorMessage;
}

class DualPingReport {
  const DualPingReport({
    required this.lan,
    required this.remote,
  });

  final EndpointPingResult lan;
  final EndpointPingResult remote;
}

class ConnectionStatus {
  const ConnectionStatus({
    required this.lanUrl,
    required this.remoteUrl,
    required this.mode,
    this.activeBaseUrl,
    this.lanLatencyMs,
    this.remoteLatencyMs,
    this.serverVersion,
    this.lastCheckedAt,
  });

  final String lanUrl;
  final String remoteUrl;
  final ConnectionMode mode;
  final String? activeBaseUrl;
  final int? lanLatencyMs;
  final int? remoteLatencyMs;
  final String? serverVersion;
  final DateTime? lastCheckedAt;

  bool get isOnline =>
      mode == ConnectionMode.lan || mode == ConnectionMode.remote;

  String get effectiveBaseUrl {
    if (activeBaseUrl != null && activeBaseUrl!.isNotEmpty) {
      return activeBaseUrl!;
    }
    if (lanUrl.isNotEmpty) return lanUrl;
    return remoteUrl;
  }

  ConnectionStatus copyWith({
    String? lanUrl,
    String? remoteUrl,
    ConnectionMode? mode,
    String? activeBaseUrl,
    bool clearActiveBaseUrl = false,
    int? lanLatencyMs,
    bool clearLanLatency = false,
    int? remoteLatencyMs,
    bool clearRemoteLatency = false,
    String? serverVersion,
    DateTime? lastCheckedAt,
  }) {
    return ConnectionStatus(
      lanUrl: lanUrl ?? this.lanUrl,
      remoteUrl: remoteUrl ?? this.remoteUrl,
      mode: mode ?? this.mode,
      activeBaseUrl:
          clearActiveBaseUrl ? null : (activeBaseUrl ?? this.activeBaseUrl),
      lanLatencyMs:
          clearLanLatency ? null : (lanLatencyMs ?? this.lanLatencyMs),
      remoteLatencyMs:
          clearRemoteLatency ? null : (remoteLatencyMs ?? this.remoteLatencyMs),
      serverVersion: serverVersion ?? this.serverVersion,
      lastCheckedAt: lastCheckedAt ?? this.lastCheckedAt,
    );
  }
}

/// Smart Dual-URL Connection Manager:
/// - Launches LAN probe (strict 1500ms connect+receive timeout) and Remote Tailscale
///   Funnel HTTPS probe (12s timeout for cold 4G TLS handshake) IN PARALLEL.
/// - Immediately prefers LAN if reachable within 1500ms; otherwise seamlessly adopts
///   the already-in-flight Remote Tailscale HTTPS connection with zero wasted wait.
/// - Automatically re-resolves when switching between Factory Wi-Fi and 4G Mobile Data.
class ConnectionManager extends StateNotifier<ConnectionStatus> {
  ConnectionManager(this._prefs, {Dio? probeDio, bool listenConnectivity = true})
      : _injectedProbeDio = probeDio,
        super(
          ConnectionStatus(
            lanUrl: _normalizeUrl(
              _prefs.getString(AppConstants.prefLanUrl) ??
                  AppConstants.defaultLanUrl,
            ),
            remoteUrl: _normalizeUrl(
              _prefs.getString(AppConstants.prefRemoteUrl) ??
                  AppConstants.defaultRemoteUrl,
            ),
            mode: ConnectionMode.checking,
          ),
        ) {
    if (listenConnectivity && probeDio == null) {
      _startConnectivityWatcher();
    }
  }

  final SharedPreferences _prefs;
  final Dio? _injectedProbeDio;
  Future<ConnectionMode>? _inflightProbe;
  StreamSubscription<List<ConnectivityResult>>? _connSub;
  String _lastNetworkSignature = '';

  ConnectionStatus get currentStatus => state;

  void _startConnectivityWatcher() {
    try {
      _connSub = Connectivity().onConnectivityChanged.listen((results) {
        final sig = results.map((r) => r.name).toList()..sort();
        final joined = sig.join(',');
        if (joined == _lastNetworkSignature) return;
        _lastNetworkSignature = joined;

        final hasNet = results.any((r) => r != ConnectivityResult.none);
        if (!hasNet) {
          markOffline();
        } else {
          // Switching Wi-Fi <-> 4G: immediately re-resolve LAN vs Tailscale Remote
          unawaited(resolveActiveEndpoint());
        }
      });
    } catch (_) {
      // Safe fallback in test / non-plugin environments
    }
  }

  static String _normalizeUrl(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    return trimmed.endsWith('/')
        ? trimmed.substring(0, trimmed.length - 1)
        : trimmed;
  }

  Future<void> updateUrls({
    required String lanUrl,
    required String remoteUrl,
    bool reProbe = true,
  }) async {
    final cleanLan = _normalizeUrl(lanUrl);
    final cleanRemote = _normalizeUrl(remoteUrl);
    await _prefs.setString(AppConstants.prefLanUrl, cleanLan);
    await _prefs.setString(AppConstants.prefRemoteUrl, cleanRemote);
    state = state.copyWith(
      lanUrl: cleanLan,
      remoteUrl: cleanRemote,
    );
    if (reProbe) {
      await resolveActiveEndpoint();
    }
  }

  Future<EndpointPingResult> _probeEndpoint(
    String baseUrl,
    Duration timeout,
  ) async {
    final clean = _normalizeUrl(baseUrl);
    if (clean.isEmpty) {
      return const EndpointPingResult(
        url: '',
        reachable: false,
        errorMessage: 'Not configured',
      );
    }

    final dio = _injectedProbeDio ??
        Dio(
          BaseOptions(
            connectTimeout: timeout,
            sendTimeout: timeout,
            receiveTimeout: timeout,
            headers: const {'Accept': 'application/json'},
          ),
        );

    final sw = Stopwatch()..start();
    try {
      final resp = await dio
          .get<Map<String, dynamic>>(
            '$clean/api/v1/health/',
            options: Options(
              sendTimeout: timeout,
              receiveTimeout: timeout,
              validateStatus: (code) => code != null && code < 500,
            ),
          )
          .timeout(timeout + const Duration(milliseconds: 600));
      sw.stop();
      if (resp.statusCode == 200 && resp.data?['status'] == 'ok') {
        return EndpointPingResult(
          url: clean,
          reachable: true,
          latencyMs: sw.elapsedMilliseconds,
          serverVersion: resp.data?['version']?.toString(),
        );
      }
      return EndpointPingResult(
        url: clean,
        reachable: false,
        latencyMs: sw.elapsedMilliseconds,
        errorMessage: 'HTTP ${resp.statusCode}',
      );
    } on TimeoutException {
      sw.stop();
      return EndpointPingResult(
        url: clean,
        reachable: false,
        errorMessage: 'timeout',
      );
    } on DioException catch (e) {
      sw.stop();
      return EndpointPingResult(
        url: clean,
        reachable: false,
        errorMessage: e.type.name,
      );
    } catch (e) {
      sw.stop();
      return EndpointPingResult(
        url: clean,
        reachable: false,
        errorMessage: e.toString(),
      );
    } finally {
      if (_injectedProbeDio == null) {
        dio.close(force: true);
      }
    }
  }

  /// Resolves the best active endpoint: prefers LAN (1.5s cap), falls back seamlessly
  /// to already-in-flight Remote Tailscale HTTPS (up to 12s for 4G cold TLS handshake).
  Future<ConnectionMode> resolveActiveEndpoint() {
    if (_inflightProbe != null) return _inflightProbe!;
    _inflightProbe = _doResolve().whenComplete(() => _inflightProbe = null);
    return _inflightProbe!;
  }

  Future<ConnectionMode> _doResolve() async {
    final lanUrl = state.lanUrl;
    final remoteUrl = state.remoteUrl;

    // Launch BOTH probes in parallel so Remote Tailscale TLS handshake warms up
    // while LAN is checked (zero wasted time when on 4G mobile data!).
    final Future<EndpointPingResult>? lanFuture = lanUrl.isNotEmpty
        ? _probeEndpoint(lanUrl, AppConstants.lanProbeTimeout)
        : null;
    final Future<EndpointPingResult>? remoteFuture = remoteUrl.isNotEmpty
        ? _probeEndpoint(remoteUrl, AppConstants.remoteProbeTimeout)
        : null;

    if (lanFuture != null) {
      final lanRes = await lanFuture;
      if (lanRes.reachable) {
        state = state.copyWith(
          mode: ConnectionMode.lan,
          activeBaseUrl: lanRes.url,
          lanLatencyMs: lanRes.latencyMs,
          serverVersion: lanRes.serverVersion,
          lastCheckedAt: DateTime.now(),
        );
        return ConnectionMode.lan;
      }
    }

    if (remoteFuture != null) {
      final remoteRes = await remoteFuture;
      if (remoteRes.reachable) {
        state = state.copyWith(
          mode: ConnectionMode.remote,
          activeBaseUrl: remoteRes.url,
          clearLanLatency: true,
          remoteLatencyMs: remoteRes.latencyMs,
          serverVersion: remoteRes.serverVersion,
          lastCheckedAt: DateTime.now(),
        );
        return ConnectionMode.remote;
      }
    }

    state = state.copyWith(
      mode: ConnectionMode.offline,
      clearActiveBaseUrl: true,
      clearLanLatency: true,
      clearRemoteLatency: true,
      lastCheckedAt: DateTime.now(),
    );
    return ConnectionMode.offline;
  }

  /// Called by Dio interceptor when an active LAN call drops (e.g. leaving factory Wi-Fi).
  /// Immediately probes Tailscale Remote URL and switches transparently if reachable.
  Future<bool> failoverToRemote() async {
    if (state.remoteUrl.isEmpty) {
      state = state.copyWith(
        mode: ConnectionMode.offline,
        clearActiveBaseUrl: true,
        clearLanLatency: true,
        lastCheckedAt: DateTime.now(),
      );
      return false;
    }

    final remoteRes = await _probeEndpoint(
      state.remoteUrl,
      AppConstants.remoteProbeTimeout,
    );
    if (remoteRes.reachable) {
      state = state.copyWith(
        mode: ConnectionMode.remote,
        activeBaseUrl: remoteRes.url,
        clearLanLatency: true,
        remoteLatencyMs: remoteRes.latencyMs,
        serverVersion: remoteRes.serverVersion,
        lastCheckedAt: DateTime.now(),
      );
      return true;
    }

    state = state.copyWith(
      mode: ConnectionMode.offline,
      clearActiveBaseUrl: true,
      clearLanLatency: true,
      clearRemoteLatency: true,
      lastCheckedAt: DateTime.now(),
    );
    return false;
  }

  void markOffline() {
    state = state.copyWith(
      mode: ConnectionMode.offline,
      clearActiveBaseUrl: true,
      lastCheckedAt: DateTime.now(),
    );
  }

  /// Probes BOTH LAN and Remote in parallel for Settings & Login Diagnostics.
  Future<DualPingReport> runDualPingDiagnostics() async {
    final results = await Future.wait([
      _probeEndpoint(state.lanUrl, AppConstants.lanProbeTimeout),
      _probeEndpoint(state.remoteUrl, AppConstants.remoteProbeTimeout),
    ]);
    final lanRes = results[0];
    final remoteRes = results[1];

    if (lanRes.reachable) {
      state = state.copyWith(
        mode: ConnectionMode.lan,
        activeBaseUrl: lanRes.url,
        lanLatencyMs: lanRes.latencyMs,
        remoteLatencyMs: remoteRes.latencyMs,
        clearRemoteLatency: !remoteRes.reachable,
        serverVersion: lanRes.serverVersion,
        lastCheckedAt: DateTime.now(),
      );
    } else if (remoteRes.reachable) {
      state = state.copyWith(
        mode: ConnectionMode.remote,
        activeBaseUrl: remoteRes.url,
        clearLanLatency: true,
        remoteLatencyMs: remoteRes.latencyMs,
        serverVersion: remoteRes.serverVersion,
        lastCheckedAt: DateTime.now(),
      );
    } else {
      state = state.copyWith(
        mode: ConnectionMode.offline,
        clearActiveBaseUrl: true,
        clearLanLatency: true,
        clearRemoteLatency: true,
        lastCheckedAt: DateTime.now(),
      );
    }

    return DualPingReport(lan: lanRes, remote: remoteRes);
  }

  @override
  void dispose() {
    _connSub?.cancel();
    super.dispose();
  }
}

final connectionManagerProvider =
    StateNotifierProvider<ConnectionManager, ConnectionStatus>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  return ConnectionManager(prefs);
});
