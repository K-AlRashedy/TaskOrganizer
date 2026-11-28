import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/config/app_preferences.dart';
import '../../core/config/connection_manager.dart';
import '../../core/l10n/generated/app_localizations.dart';
import '../../core/l10n/l10n_helpers.dart';
import '../../core/sync/photo_compressor.dart';
import '../../core/sync/sync_engine.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/connection_status_pill.dart';
import '../auth/auth_provider.dart';
import '../auth/qr_scanner_screen.dart';
import '../reports/reports_provider.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  late final TextEditingController _lanCtrl;
  late final TextEditingController _remoteCtrl;
  bool _testing = false;
  DualPingReport? _pingReport;

  @override
  void initState() {
    super.initState();
    final conn = ref.read(connectionManagerProvider);
    _lanCtrl = TextEditingController(text: conn.lanUrl);
    _remoteCtrl = TextEditingController(text: conn.remoteUrl);
  }

  @override
  void dispose() {
    _lanCtrl.dispose();
    _remoteCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveAndPing() async {
    setState(() => _testing = true);
    await ref.read(connectionManagerProvider.notifier).updateUrls(
          lanUrl: _lanCtrl.text,
          remoteUrl: _remoteCtrl.text,
          reProbe: false,
        );
    final report = await ref
        .read(connectionManagerProvider.notifier)
        .runDualPingDiagnostics();
    if (mounted) {
      setState(() {
        _pingReport = report;
        _testing = false;
      });
    }
  }

  Future<void> _scanQr() async {
    final l10n = AppLocalizations.of(context)!;
    final res = await Navigator.of(context).push<ScannedServerConfig>(
      MaterialPageRoute(builder: (_) => const QrScannerScreen()),
    );
    if (res != null && mounted) {
      setState(() {
        if (res.lanUrl.isNotEmpty) _lanCtrl.text = res.lanUrl;
        if (res.remoteUrl.isNotEmpty) _remoteCtrl.text = res.remoteUrl;
      });
      await _saveAndPing();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.qrAppliedSuccess)),
        );
      }
    }
  }

  Future<void> _showOnboardingQrDialog() async {
    final l10n = AppLocalizations.of(context)!;
    final conn = ref.read(connectionManagerProvider);
    Map<String, String> payload = {
      'lan_url': conn.lanUrl,
      'remote_url': conn.remoteUrl,
    };

    if (conn.isOnline) {
      try {
        payload = await ref.read(reportsRepositoryProvider).fetchSetupQrPayload();
      } catch (_) {}
    }

    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.showQrForTeam),
        content: SizedBox(
          width: 260,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: QrImageView(
                  data: jsonEncode(payload),
                  version: QrVersions.auto,
                  size: 210,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'LAN: ${payload['lan_url'] ?? '-'}\nRemote: ${payload['remote_url'] ?? '-'}',
                style: const TextStyle(fontSize: 12),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(l10n.close),
          ),
        ],
      ),
    );
  }

  Future<void> _clearImageCache() async {
    final l10n = AppLocalizations.of(context)!;
    await DefaultCacheManager().emptyCache();
    final queue = ref.read(syncQueueStreamProvider).valueOrNull ?? const [];
    final protected =
        queue.map((e) => e.localFilePath).whereType<String>().toSet();
    await PhotoCompressor.clearSyncedLocalPhotos(protected);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.cacheCleared)),
      );
    }
  }

  Future<void> _confirmLogout() async {
    final l10n = AppLocalizations.of(context)!;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.logoutConfirmTitle),
        content: Text(l10n.logoutConfirmMessage),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l10n.logoutButton),
          ),
        ],
      ),
    );
    if (ok == true) {
      await ref.read(authProvider.notifier).logout();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final prefs = ref.watch(appPreferencesProvider);
    final conn = ref.watch(connectionManagerProvider);
    final syncState = ref.watch(syncEngineProvider);
    final queueAsync = ref.watch(syncQueueStreamProvider);
    final user = ref.watch(authProvider).user;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.settingsTitle),
        actions: const [ConnectionStatusPill()],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
        children: [
          // 1. Language & Theme Card
          _SectionTitle(l10n.appearanceSection),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(l10n.languageLabel,
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  SegmentedButton<String>(
                    segments: [
                      ButtonSegment(
                          value: 'ar', label: Text(l10n.arabicOption)),
                      ButtonSegment(
                          value: 'en', label: Text(l10n.englishOption)),
                    ],
                    selected: {prefs.locale.languageCode},
                    onSelectionChanged: (sel) {
                      ref
                          .read(authProvider.notifier)
                          .updatePreferredLanguage(sel.first);
                    },
                  ),
                  const SizedBox(height: 16),
                  Text(l10n.themeLabel,
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  SegmentedButton<ThemeMode>(
                    segments: [
                      ButtonSegment(
                          value: ThemeMode.system,
                          label: Text(l10n.themeSystem)),
                      ButtonSegment(
                          value: ThemeMode.light, label: Text(l10n.themeLight)),
                      ButtonSegment(
                          value: ThemeMode.dark, label: Text(l10n.themeDark)),
                    ],
                    selected: {prefs.themeMode},
                    onSelectionChanged: (sel) {
                      ref
                          .read(appPreferencesProvider.notifier)
                          .setThemeMode(sel.first);
                    },
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),

          // 2. Smart Dual-URL Diagnostics & QR Onboarding
          _SectionTitle(l10n.networkSection),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Text('${l10n.activeModeLabel}: ',
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                      StatusPill(
                        label: switch (conn.mode) {
                          ConnectionMode.lan => l10n.connLan,
                          ConnectionMode.remote => l10n.connRemote,
                          ConnectionMode.checking => l10n.connChecking,
                          ConnectionMode.offline => l10n.connOffline,
                        },
                        color: switch (conn.mode) {
                          ConnectionMode.lan => AppColors.success,
                          ConnectionMode.remote => AppColors.royalBlue,
                          ConnectionMode.checking => AppColors.muted,
                          ConnectionMode.offline => AppColors.warning,
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _lanCtrl,
                    decoration: InputDecoration(
                      labelText: l10n.lanUrlLabel,
                      prefixIcon: const Icon(Icons.wifi_rounded),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _remoteCtrl,
                    decoration: InputDecoration(
                      labelText: l10n.remoteUrlLabel,
                      prefixIcon: const Icon(Icons.public_rounded),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _testing ? null : _saveAndPing,
                          icon: _testing
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.speed_rounded, size: 18),
                          label: Text(l10n.testConnections),
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        onPressed: _scanQr,
                        icon: const Icon(Icons.qr_code_scanner_rounded,
                            size: 18),
                        label: Text(l10n.scanQrSetup),
                      ),
                    ],
                  ),
                  if (_pingReport != null) ...[
                    const SizedBox(height: 10),
                    _DiagLine(
                      title: l10n.connLan,
                      res: _pingReport!.lan,
                    ),
                    const SizedBox(height: 6),
                    _DiagLine(
                      title: l10n.connRemote,
                      res: _pingReport!.remote,
                    ),
                  ],
                  if (user?.canViewQrSetup ?? false) ...[
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: _showOnboardingQrDialog,
                      icon: const Icon(Icons.qr_code_2_rounded),
                      label: Text(l10n.showQrForTeam),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),

          // 3. Offline Sync Queue Inspector
          _SectionTitle(l10n.syncQueueSection),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: syncState.isSyncing
                              ? null
                              : () => ref
                                  .read(syncEngineProvider.notifier)
                                  .syncNow(),
                          icon: syncState.isSyncing
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.sync_rounded, size: 18),
                          label: Text(l10n.syncNowButton),
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        onPressed: syncState.isSyncing
                            ? null
                            : () => ref
                                .read(syncEngineProvider.notifier)
                                .syncNow(forceRetryAll: true),
                        icon: const Icon(Icons.refresh_rounded, size: 18),
                        label: Text(l10n.retryAllFailed),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  queueAsync.when(
                    loading: () => const LinearProgressIndicator(),
                    error: (_, __) => Text(l10n.errorGeneric),
                    data: (items) {
                      if (items.isEmpty) {
                        return Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: AppColors.success.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.check_circle_rounded,
                                  color: AppColors.success),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  l10n.syncQueueEmpty,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      }
                      return Column(
                        children: items
                            .map(
                              (item) => ListTile(
                                contentPadding: EdgeInsets.zero,
                                leading: Icon(
                                  item.status == 'FAILED'
                                      ? Icons.error_outline_rounded
                                      : Icons.cloud_upload_outlined,
                                  color: item.status == 'FAILED'
                                      ? AppColors.danger
                                      : AppColors.warning,
                                ),
                                title: Text(
                                  item.actionType,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13.5,
                                  ),
                                ),
                                subtitle: Text(
                                  item.lastError ??
                                      L10nLabels.syncStatus(l10n, item.status),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 12),
                                ),
                                trailing: TextButton(
                                  onPressed: () => ref
                                      .read(syncEngineProvider.notifier)
                                      .retrySingleItem(item.id),
                                  child: Text(l10n.retryItem),
                                ),
                              ),
                            )
                            .toList(),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),

          // 4. Local Image Cache Manager
          _SectionTitle(l10n.cacheSection),
          Card(
            child: ListTile(
              leading: const Icon(Icons.cleaning_services_rounded,
                  color: AppColors.primaryBlue),
              title: Text(l10n.clearImageCache),
              onTap: _clearImageCache,
            ),
          ),
          const SizedBox(height: 18),

          // 5. Account & Sign Out
          _SectionTitle(l10n.accountSection),
          Card(
            child: Column(
              children: [
                if (user != null)
                  ListTile(
                    leading: CircleAvatar(
                      backgroundColor: AppColors.primaryBlue,
                      child: Text(
                        user.displayName.isNotEmpty
                            ? user.displayName[0].toUpperCase()
                            : 'U',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    title: Text(
                      user.displayName,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      '${L10nLabels.role(l10n, user.role)} (@${user.username})',
                    ),
                  ),
                const Divider(height: 1),
                ListTile(
                  leading:
                      const Icon(Icons.logout_rounded, color: AppColors.danger),
                  title: Text(
                    l10n.logoutButton,
                    style: const TextStyle(
                      color: AppColors.danger,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  onTap: _confirmLogout,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, left: 4, right: 4),
      child: Text(
        text,
        style: Theme.of(context).textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
              color: AppColors.primaryBlue,
            ),
      ),
    );
  }
}

class _DiagLine extends StatelessWidget {
  const _DiagLine({required this.title, required this.res});

  final String title;
  final EndpointPingResult res;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final col = res.reachable ? AppColors.success : AppColors.danger;
    final statusTxt = res.url.isEmpty
        ? l10n.notConfigured
        : (res.reachable
            ? l10n.reachableMs(res.latencyMs ?? 0)
            : l10n.unreachable);

    return Row(
      children: [
        Icon(
          res.reachable ? Icons.check_circle_rounded : Icons.cancel_rounded,
          color: col,
          size: 18,
        ),
        const SizedBox(width: 8),
        Text('$title: ', style: const TextStyle(fontWeight: FontWeight.w700)),
        Expanded(
          child: Text(
            statusTxt,
            style: TextStyle(color: col, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }
}
