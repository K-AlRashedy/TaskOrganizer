import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/auth_provider.dart';
import '../config/connection_manager.dart';
import '../l10n/generated/app_localizations.dart';
import '../l10n/l10n_helpers.dart';
import '../notifications/notification_service.dart';
import '../notifications/notifications_sheet.dart';
import '../sync/sync_engine.dart';
import '../theme/app_theme.dart';
import 'ui_kit.dart';

/// Compact AppBar Connection Status Pill:
/// Green `LAN` / Blue `Remote` / Amber `Offline · N` pill with 6px status dot
/// + clean circular User Avatar button opening `/settings`.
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
    final unreadNotifs = ref.watch(
      notificationCenterProvider.select((s) => s.unreadCount),
    );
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
          Material(
            color: palette.bg,
            shape: StadiumBorder(
              side: BorderSide(color: palette.dot.withValues(alpha: 0.25)),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap ??
                  () {
                    if (conn.isOnline && pendingCount > 0) {
                      ref.read(syncEngineProvider.notifier).syncNow();
                    } else {
                      context.push('/settings');
                    }
                  },
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8.5, vertical: 4.5),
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
                    const SizedBox(width: 5),
                    Text(
                      label,
                      style: TextStyle(
                        color: palette.text,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        fontFeatures: AppTheme.tabularNums,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (user != null) ...[
            const SizedBox(width: 6),
            Stack(
              clipBehavior: Clip.none,
              children: [
                Material(
                  color: AppColors.subtle(isDark),
                  shape: CircleBorder(
                    side: BorderSide(color: AppColors.border(isDark)),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => showNotificationsSheet(context, ref),
                    child: SizedBox(
                      width: 34,
                      height: 34,
                      child: Icon(
                        unreadNotifs > 0
                            ? Icons.notifications_active_rounded
                            : Icons.notifications_outlined,
                        size: 18,
                        color: unreadNotifs > 0
                            ? AppColors.primaryBlue
                            : AppColors.textSecondary(isDark),
                      ),
                    ),
                  ),
                ),
                if (unreadNotifs > 0)
                  PositionedDirectional(
                    top: -3,
                    end: -3,
                    child: IgnorePointer(
                      child: Container(
                        constraints: const BoxConstraints(
                          minWidth: 17,
                          minHeight: 17,
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        decoration: BoxDecoration(
                          color: AppColors.danger,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: AppColors.surface(isDark),
                            width: 1.5,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          unreadNotifs > 99 ? '99+' : '$unreadNotifs',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                            fontFeatures: AppTheme.tabularNums,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
          if (showAvatar && user != null) ...[
            const SizedBox(width: 6),
            InkWell(
              borderRadius: BorderRadius.circular(999),
              onTap: () => context.push('/settings'),
              child: AvatarCircle(
                name: user.displayName,
                size: 32,
                solid: true,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Soft-tinted semantic status pill with `6px` colored status dot and stadium radius.
class StatusPill extends StatelessWidget {
  const StatusPill({
    super.key,
    required this.label,
    required this.color,
    this.icon,
    this.compact = false,
  });

  final String label;
  final Color color;
  final IconData? icon;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = AppColors.pillPalette(color, isDark: isDark);

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 10,
        vertical: compact ? 3 : 4,
      ),
      decoration: BoxDecoration(
        color: palette.bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: palette.dot.withValues(alpha: 0.2)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null)
            Icon(icon, size: compact ? 11 : 12, color: palette.text)
          else
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: palette.dot,
                shape: BoxShape.circle,
              ),
            ),
          const SizedBox(width: 5.5),
          Text(
            label,
            style: TextStyle(
              color: palette.text,
              fontSize: compact ? 11 : 11.5,
              fontWeight: FontWeight.w700,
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
        compact: true,
      ),
    );
  }
}
