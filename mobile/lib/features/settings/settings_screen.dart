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
import '../../core/widgets/responsive_layout.dart';
import '../../core/widgets/ui_kit.dart';
import '../auth/auth_provider.dart';
import '../auth/qr_scanner_screen.dart';
import '../chat/chat_provider.dart';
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
        payload =
            await ref.read(reportsRepositoryProvider).fetchSetupQrPayload();
      } catch (_) {}
    }

    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          l10n.showQrForTeam,
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
        ),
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
                  border: Border.all(color: AppColors.borderLight),
                ),
                child: QrImageView(
                  data: jsonEncode(payload),
                  version: QrVersions.auto,
                  size: 204,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'LAN: ${payload['lan_url'] ?? '-'}\nRemote: ${payload['remote_url'] ?? '-'}',
                style: const TextStyle(
                  fontSize: 12,
                  fontFeatures: AppTheme.tabularNums,
                ),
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = AppColors.textSecondary(isDark);

    final isWideContent = AppBreakpoints.useTwoColumnContent(context);
    final isArabic = prefs.isArabic;
    final mutePrefs = ref.watch(chatRoomsStateProvider).mutePrefs;
    final chatNotifier = ref.read(chatRoomsStateProvider.notifier);

    final muteSettingsWidget = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          title: isArabic
              ? 'إعدادات كتم الإشعارات (Mute)'
              : 'Notification Mute Settings',
        ),
        const SizedBox(height: 10),
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              SwitchListTile(
                value: mutePrefs.muteAllChat,
                onChanged: (v) =>
                    chatNotifier.updateMutePref('mute_all_chat', v),
                activeThumbColor: AppColors.primaryBlue,
                title: Text(
                  isArabic
                      ? 'كتم جميع إشعارات الشات'
                      : 'Mute all chat notifications',
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: Text(
                  isArabic
                      ? 'إيقاف تنبيهات الجروب والرسائل الخاصة'
                      : 'Silence group & direct messages',
                  style: TextStyle(fontSize: 11.5, color: muted),
                ),
              ),
              Divider(height: 1, color: AppColors.border(isDark)),
              SwitchListTile(
                value: mutePrefs.muteGroupChat,
                onChanged: (v) =>
                    chatNotifier.updateMutePref('mute_group_chat', v),
                activeThumbColor: AppColors.primaryBlue,
                title: Text(
                  isArabic
                      ? 'كتم إشعارات جروب الفريق'
                      : 'Mute team group chat',
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Divider(height: 1, color: AppColors.border(isDark)),
              SwitchListTile(
                value: mutePrefs.muteDirectChat,
                onChanged: (v) =>
                    chatNotifier.updateMutePref('mute_direct_chat', v),
                activeThumbColor: AppColors.primaryBlue,
                title: Text(
                  isArabic
                      ? 'كتم إشعارات الرسائل الخاصة'
                      : 'Mute private DMs',
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Divider(height: 1, color: AppColors.border(isDark)),
              SwitchListTile(
                value: mutePrefs.muteSystemAlerts,
                onChanged: (v) =>
                    chatNotifier.updateMutePref('mute_system_alerts', v),
                activeThumbColor: AppColors.primaryBlue,
                title: Text(
                  isArabic
                      ? 'كتم إشعارات المشاريع والنظام'
                      : 'Mute system & project alerts',
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );

    final profileWidget = user == null
        ? null
        : AppCard(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                AvatarCircle(
                  name: user.displayName,
                  size: 48,
                  solid: true,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user.displayName,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Directionality(
                            textDirection: TextDirection.ltr,
                            child: Text(
                              '@${user.username}',
                              style: TextStyle(fontSize: 12.5, color: muted),
                            ),
                          ),
                          StatusPill(
                            compact: true,
                            label: L10nLabels.role(l10n, user.role),
                            color: AppColors.primaryBlue,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );

    final appearanceWidget = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(title: l10n.appearanceSection),
        const SizedBox(height: 10),
        AppCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.languageLabel,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: muted,
                ),
              ),
              const SizedBox(height: 8),
              AppSegmentedControl<String>(
                options: const [
                  (value: 'ar', label: 'العربية'),
                  (value: 'en', label: 'English'),
                ],
                selected: prefs.locale.languageCode,
                onChanged: (langCode) {
                  ref
                      .read(authProvider.notifier)
                      .updatePreferredLanguage(langCode);
                },
              ),
              const SizedBox(height: 16),
              Text(
                l10n.themeLabel,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: muted,
                ),
              ),
              const SizedBox(height: 8),
              AppSegmentedControl<ThemeMode>(
                options: [
                  (value: ThemeMode.system, label: l10n.themeSystem),
                  (value: ThemeMode.light, label: l10n.themeLight),
                  (value: ThemeMode.dark, label: l10n.themeDark),
                ],
                selected: prefs.themeMode,
                onChanged: (mode) {
                  ref
                      .read(appPreferencesProvider.notifier)
                      .setThemeMode(mode);
                },
              ),
            ],
          ),
        ),
      ],
    );

    final networkWidget = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(title: l10n.networkSection),
        const SizedBox(height: 10),
        AppCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Text(
                    l10n.activeModeLabel,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: muted,
                    ),
                  ),
                  const Spacer(),
                  StatusPill(
                    label: switch (conn.mode) {
                      ConnectionMode.lan => l10n.connLan,
                      ConnectionMode.remote => l10n.connRemote,
                      ConnectionMode.checking => l10n.connChecking,
                      ConnectionMode.offline => l10n.connOffline,
                    },
                    color: switch (conn.mode) {
                      ConnectionMode.lan => AppColors.success,
                      ConnectionMode.remote => AppColors.primaryBlue,
                      ConnectionMode.checking => AppColors.muted,
                      ConnectionMode.offline => AppColors.warning,
                    },
                  ),
                ],
              ),
              const SizedBox(height: 14),
              LabeledField(
                label: l10n.lanUrlLabel,
                child: TextField(
                  controller: _lanCtrl,
                  textDirection: TextDirection.ltr,
                  keyboardType: TextInputType.url,
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.wifi_rounded, size: 19),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              LabeledField(
                label: l10n.remoteUrlLabel,
                child: TextField(
                  controller: _remoteCtrl,
                  textDirection: TextDirection.ltr,
                  keyboardType: TextInputType.url,
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.public_rounded, size: 19),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 48,
                      child: FilledButton.icon(
                        onPressed: _testing ? null : _saveAndPing,
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          minimumSize: const Size(0, 48),
                        ),
                        icon: _testing
                            ? const SizedBox(
                                width: 15,
                                height: 15,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.speed_rounded, size: 17),
                        label: Text(
                          l10n.testConnections,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12.5),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: SizedBox(
                      height: 48,
                      child: OutlinedButton.icon(
                        onPressed: _scanQr,
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          minimumSize: const Size(0, 48),
                        ),
                        icon: const Icon(
                          Icons.qr_code_scanner_rounded,
                          size: 17,
                        ),
                        label: Text(
                          l10n.scanQrSetup,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12.5),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              if (_pingReport != null) ...[
                const SizedBox(height: 12),
                AppCard(
                  padding: const EdgeInsets.all(12),
                  backgroundColor: AppColors.canvas(isDark),
                  child: Column(
                    children: [
                      _DiagLine(title: l10n.connLan, res: _pingReport!.lan),
                      const Divider(height: 16),
                      _DiagLine(
                        title: l10n.connRemote,
                        res: _pingReport!.remote,
                      ),
                    ],
                  ),
                ),
              ],
              if (user?.canViewQrSetup ?? false) ...[
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: _showOnboardingQrDialog,
                  icon: const Icon(Icons.qr_code_2_rounded, size: 19),
                  label: Text(l10n.showQrForTeam),
                ),
              ],
            ],
          ),
        ),
      ],
    );

    final syncQueueWidget = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(title: l10n.syncQueueSection),
        const SizedBox(height: 10),
        AppCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: syncState.isSyncing
                          ? null
                          : () =>
                              ref.read(syncEngineProvider.notifier).syncNow(),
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
              const SizedBox(height: 14),
              queueAsync.when(
                loading: () => const LinearProgressIndicator(),
                error: (_, __) => Text(l10n.errorGeneric),
                data: (items) {
                  if (items.isEmpty) {
                    return Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.pillPalette(
                          AppColors.success,
                          isDark: isDark,
                        ).bg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: AppColors.success.withValues(alpha: 0.25),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.check_circle_rounded,
                            color: AppColors.success,
                            size: 20,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              l10n.syncQueueEmpty,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }
                  return Column(
                    children: items.asMap().entries.map((entry) {
                      final item = entry.value;
                      final isFailed = item.status == 'FAILED';
                      return Column(
                        children: [
                          if (entry.key > 0)
                            Divider(
                              height: 18,
                              color: AppColors.border(isDark),
                            ),
                          Row(
                            children: [
                              Icon(
                                isFailed
                                    ? Icons.error_outline_rounded
                                    : Icons.cloud_upload_outlined,
                                color: isFailed
                                    ? AppColors.danger
                                    : AppColors.warning,
                                size: 20,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.actionType,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 13,
                                      ),
                                    ),
                                    Text(
                                      item.lastError ??
                                          L10nLabels.syncStatus(
                                            l10n,
                                            item.status,
                                          ),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: muted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              TextButton(
                                onPressed: () => ref
                                    .read(syncEngineProvider.notifier)
                                    .retrySingleItem(item.id),
                                child: Text(l10n.retryItem),
                              ),
                            ],
                          ),
                        ],
                      );
                    }).toList(),
                  );
                },
              ),
            ],
          ),
        ),
      ],
    );

    final accountWidget = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(title: l10n.accountSection),
        const SizedBox(height: 10),
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              InkWell(
                onTap: _clearImageCache,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 15,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: AppColors.pillPalette(
                            AppColors.primaryBlue,
                            isDark: isDark,
                          ).bg,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.cleaning_services_rounded,
                          size: 17,
                          color: AppColors.primaryBlue,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          l10n.clearImageCache,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 20,
                        color: muted,
                      ),
                    ],
                  ),
                ),
              ),
              Divider(height: 1, color: AppColors.border(isDark)),
              InkWell(
                onTap: _confirmLogout,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 15,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: AppColors.pillPalette(
                            AppColors.danger,
                            isDark: isDark,
                          ).bg,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.logout_rounded,
                          size: 17,
                          color: AppColors.danger,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          l10n.logoutButton,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AppColors.danger,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.settingsTitle),
        actions: const [ConnectionStatusPill(showAvatar: false)],
      ),
      body: ListView(
        padding: AppBreakpoints.pagePadding(
          context,
          bottomMobile: 40,
          bottomWide: 40,
        ),
        children: [
          AdaptiveContainer(
            maxWidth: isWideContent ? 1240 : 720,
            child: isWideContent
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 5,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (profileWidget != null) ...[
                              profileWidget,
                              const SizedBox(height: 20),
                            ],
                            appearanceWidget,
                            const SizedBox(height: 20),
                            muteSettingsWidget,
                            const SizedBox(height: 20),
                            accountWidget,
                          ],
                        ),
                      ),
                      const SizedBox(width: 20),
                      Expanded(
                        flex: 7,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            networkWidget,
                            const SizedBox(height: 20),
                            syncQueueWidget,
                          ],
                        ),
                      ),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (profileWidget != null) ...[
                        profileWidget,
                        const SizedBox(height: 20),
                      ],
                      appearanceWidget,
                      const SizedBox(height: 20),
                      muteSettingsWidget,
                      const SizedBox(height: 20),
                      networkWidget,
                      const SizedBox(height: 20),
                      syncQueueWidget,
                      const SizedBox(height: 20),
                      accountWidget,
                    ],
                  ),
          ),
        ],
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
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
        ),
        StatusPill(label: statusTxt, color: col, compact: true),
      ],
    );
  }
}
