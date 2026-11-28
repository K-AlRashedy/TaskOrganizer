import 'dart:async';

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
/// Step 1: Probes LAN URL with strict 1000ms timeout (zero external bandwidth, ultra-fast uploads).
/// Step 2: Falls back to Tailscale Funnel Remote HTTPS URL with 3500ms timeout.
/// Step 3: Sets ConnectionMode.offline if both fail.
/// Supports transparent live LAN -> Remote auto-failover when leaving factory Wi-Fi.
class ConnectionManager extends StateNotifier<ConnectionStatus> {
  ConnectionManager(this._prefs, {Dio? probeDio})
      : _probeDio = probeDio ?? Dio(),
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
        );

  final SharedPreferences _prefs;
  final Dio _probeDio;
  Future<ConnectionMode>? _inflightProbe;

  ConnectionStatus get currentStatus => state;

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

    final sw = Stopwatch()..start();
    try {
      final resp = await _probeDio.get<Map<String, dynamic>>(
        '$clean/api/v1/health/',
        options: Options(
          sendTimeout: timeout,
          receiveTimeout: timeout,
          validateStatus: (code) => code != null && code < 500,
        ),
      );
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
    }
  }

  /// Resolves the best active endpoint following strict LAN -> Remote -> Offline order.
  Future<ConnectionMode> resolveActiveEndpoint() {
    if (_inflightProbe != null) return _inflightProbe!;
    _inflightProbe = _doResolve().whenComplete(() => _inflightProbe = null);
    return _inflightProbe!;
  }

  Future<ConnectionMode> _doResolve() async {
    // Step 1: LAN probe (strict 1000ms)
    if (state.lanUrl.isNotEmpty) {
      final lanRes = await _probeEndpoint(
        state.lanUrl,
        AppConstants.lanProbeTimeout,
      );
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

    // Step 2: Remote Tailscale Funnel probe (3500ms)
    if (state.remoteUrl.isNotEmpty) {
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
        return ConnectionMode.remote;
      }
    }

    // Step 3: Offline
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
}

final connectionManagerProvider =
    StateNotifierProvider<ConnectionManager, ConnectionStatus>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  return ConnectionManager(prefs);
});
