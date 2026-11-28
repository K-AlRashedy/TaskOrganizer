import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/auth_provider.dart';
import '../config/connection_manager.dart';
import '../l10n/generated/app_localizations.dart';
import '../l10n/l10n_helpers.dart';
import '../sync/sync_engine.dart';
import '../theme/app_theme.dart';
import 'shimmer_skeleton.dart';

/// Sleek, compact Executive AppBar cluster:
/// Minimal connection status pill (`LAN` emerald / `Remote` blue / `Offline · N` amber)
/// + clean User Avatar button opening Settings.
class ConnectionStatusPill extends ConsumerWidget {
  const ConnectionStatusPill({
    super.key,
    this.onTap,
    this.showAvatar = true,
  });

  final VoidCallback? onTap;
  final bool showAvatar;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final conn = ref.watch(connectionManagerProvider);
    final syncState = ref.watch(syncEngineProvider);
    final pendingCount = ref.watch(pendingSyncCountProvider).valueOrNull ?? 0;
    final user = ref.watch(authProvider).user;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    late final Color seedColor;
    late final String label;

    switch (conn.mode) {
      case ConnectionMode.lan:
        seedColor = AppColors.success;
        label = pendingCount > 0
            ? '${l10n.connLan} · $pendingCount'
            : l10n.connLan;
        break;
      case ConnectionMode.remote:
        seedColor = AppColors.info;
        label = pendingCount > 0
            ? '${l10n.connRemote} · $pendingCount'
            : l10n.connRemote;
        break;
      case ConnectionMode.checking:
        seedColor = AppColors.muted;
        label = l10n.connChecking;
        break;
      case ConnectionMode.offline:
        seedColor = AppColors.warning;
        label = pendingCount > 0
            ? '${l10n.connOffline} · $pendingCount'
            : l10n.connOffline;
        break;
    }

    final palette = AppColors.pillPalette(seedColor, isDark: isDark);

    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 12),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(999),
            onTap: onTap ??
                () {
                  if (conn.isOnline && pendingCount > 0) {
                    ref.read(syncEngineProvider.notifier).syncNow();
                  } else {
                    context.push('/settings');
                  }
                },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: palette.bg,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: palette.dot.withValues(alpha: 0.22),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (syncState.isSyncing)
                    SizedBox(
                      width: 8,
                      height: 8,
                      child: CircularProgressIndicator(
                        strokeWidth: 1.6,
                        color: palette.text,
                      ),
                    )
                  else
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: palette.dot,
                        shape: BoxShape.circle,
                      ),
                    ),
                  const SizedBox(width: 6),
                  Text(
                    label,
                    style: TextStyle(
                      color: palette.text,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      fontFeatures: AppTheme.tabularNums,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (showAvatar && user != null) ...[
            const SizedBox(width: 8),
            InkWell(
              borderRadius: BorderRadius.circular(999),
              onTap: () => context.push('/settings'),
              child: Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: AppColors.primaryBlue,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.18),
                  ),
                ),
                alignment: Alignment.center,
                child: Text(
                  userInitials(user.displayName),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Semantic Status Pill: rounded-full, soft tinted background + crisp text + 6px status dot.
class StatusPill extends StatelessWidget {
  const StatusPill({
    super.key,
    required this.label,
    required this.color,
    this.icon,
  });

  final String label;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = AppColors.pillPalette(color, isDark: isDark);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
      decoration: BoxDecoration(
        color: palette.bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: palette.dot.withValues(alpha: 0.2)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null)
            Icon(icon, size: 11, color: palette.text)
          else
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: palette.dot,
                shape: BoxShape.circle,
              ),
            ),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              color: palette.text,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              fontFeatures: AppTheme.tabularNums,
            ),
          ),
        ],
      ),
    );
  }
}

class SyncStatusBadge extends StatelessWidget {
  const SyncStatusBadge({
    super.key,
    required this.syncStatus,
    this.onRetry,
  });

  final String syncStatus;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    if (syncStatus == 'SYNCED') {
      return const SizedBox.shrink();
    }
    final isFailed = syncStatus == 'FAILED';
    final color = isFailed ? AppColors.danger : AppColors.warning;
    return InkWell(
      onTap: isFailed ? onRetry : null,
      borderRadius: BorderRadius.circular(999),
      child: StatusPill(
        label: L10nLabels.syncStatus(l10n, syncStatus),
        color: color,
      ),
    );
  }
}
