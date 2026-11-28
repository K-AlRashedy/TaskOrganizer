import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../config/connection_manager.dart';
import '../l10n/generated/app_localizations.dart';
import '../l10n/l10n_helpers.dart';
import '../sync/sync_engine.dart';
import '../theme/app_theme.dart';

/// Persistent AppBar status pill:
/// - Green: LAN / شبكة محلية
/// - Blue: Remote / اتصال خارجي
/// - Amber: Offline (N pending) / أوفلاين (بانتظار رفع N)
class ConnectionStatusPill extends ConsumerWidget {
  const ConnectionStatusPill({super.key, this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final conn = ref.watch(connectionManagerProvider);
    final syncState = ref.watch(syncEngineProvider);
    final pendingCount = ref.watch(pendingSyncCountProvider).valueOrNull ?? 0;

    late final Color color;
    late final IconData icon;
    late final String label;

    switch (conn.mode) {
      case ConnectionMode.lan:
        color = AppColors.success;
        icon = Icons.wifi_rounded;
        label = pendingCount > 0
            ? '${l10n.connLan} ($pendingCount)'
            : l10n.connLan;
        break;
      case ConnectionMode.remote:
        color = AppColors.royalBlue;
        icon = Icons.public_rounded;
        label = pendingCount > 0
            ? '${l10n.connRemote} ($pendingCount)'
            : l10n.connRemote;
        break;
      case ConnectionMode.checking:
        color = AppColors.muted;
        icon = Icons.sync_rounded;
        label = l10n.connChecking;
        break;
      case ConnectionMode.offline:
        color = AppColors.warning;
        icon = Icons.cloud_off_rounded;
        label = pendingCount > 0
            ? l10n.connOfflinePending(pendingCount)
            : l10n.connOffline;
        break;
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: onTap ??
            () {
              if (conn.isOnline && pendingCount > 0) {
                ref.read(syncEngineProvider.notifier).syncNow();
              } else {
                context.go('/settings');
              }
            },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: color.withValues(alpha: 0.45)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (syncState.isSyncing)
                SizedBox(
                  width: 13,
                  height: 13,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: color,
                  ),
                )
              else
                Icon(icon, size: 15, color: color),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  color: color,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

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
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.32)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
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
    final icon = isFailed ? Icons.error_outline_rounded : Icons.schedule_rounded;
    return InkWell(
      onTap: isFailed ? onRetry : null,
      borderRadius: BorderRadius.circular(10),
      child: StatusPill(
        label: L10nLabels.syncStatus(l10n, syncStatus),
        color: color,
        icon: icon,
      ),
    );
  }
}
