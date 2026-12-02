import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../config/app_preferences.dart';
import '../theme/app_theme.dart';
import '../widgets/ui_kit.dart';
import 'notification_service.dart';

/// Opens a sleek Executive Notifications Sheet (modal bottom sheet on phone,
/// centered side/modal sheet on tablets) showing live system alerts.
Future<void> showNotificationsSheet(BuildContext context, WidgetRef ref) async {
  ref.read(notificationCenterProvider.notifier).fetchLatestList();
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    constraints: const BoxConstraints(maxWidth: 580),
    builder: (_) => const _NotificationsSheetBody(),
  );
}

class _NotificationsSheetBody extends ConsumerWidget {
  const _NotificationsSheetBody();

  IconData _iconForEvent(String eventType) {
    if (eventType.startsWith('DOC_')) return Icons.architecture_rounded;
    if (eventType.startsWith('CHAT_')) return Icons.chat_rounded;
    if (eventType.contains('DELETED')) return Icons.delete_outline_rounded;
    if (eventType.startsWith('PROJECT_')) return Icons.folder_rounded;
    if (eventType.startsWith('TASK_')) return Icons.task_alt_rounded;
    if (eventType.startsWith('UPDATE_')) return Icons.campaign_rounded;
    if (eventType.startsWith('COMMENT_')) return Icons.chat_bubble_rounded;
    if (eventType == 'ATTENDANCE_SAVED') return Icons.fact_check_rounded;
    if (eventType == 'TEAM_UPDATED') return Icons.group_rounded;
    return Icons.notifications_active_rounded;
  }

  Color _colorForEvent(String eventType) {
    if (eventType == 'DOC_APPROVED') return AppColors.success;
    if (eventType == 'DOC_CHANGES_REQUESTED') return AppColors.danger;
    if (eventType.startsWith('DOC_')) return AppColors.primaryBlue;
    if (eventType == 'CHAT_GROUP') return AppColors.success;
    if (eventType == 'CHAT_DIRECT') return AppColors.indigo;
    if (eventType.contains('DELETED')) return AppColors.danger;
    if (eventType == 'ATTENDANCE_SAVED') return AppColors.success;
    if (eventType.startsWith('UPDATE_')) return AppColors.warning;
    if (eventType.startsWith('COMMENT_')) return AppColors.indigo;
    return AppColors.primaryBlue;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(notificationCenterProvider);
    final isArabic = ref.watch(appPreferencesProvider).isArabic;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = AppColors.textSecondary(isDark);

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.68,
      minChildSize: 0.42,
      maxChildSize: 0.9,
      builder: (ctx, scrollCtrl) => Column(
        children: [
          const SizedBox(height: 12),
          const SheetHandle(),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 16, 12),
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
                    Icons.notifications_active_rounded,
                    size: 18,
                    color: AppColors.primaryBlue,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    isArabic ? 'الإشعارات المباشرة' : 'Live Notifications',
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                if (state.unreadCount > 0)
                  TextButton(
                    onPressed: () => ref
                        .read(notificationCenterProvider.notifier)
                        .markAllRead(),
                    child: Text(
                      isArabic ? 'تحديد الكل كمقروء' : 'Mark all read',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Divider(height: 1, color: AppColors.border(isDark)),
          Expanded(
            child: state.isLoading && state.items.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : state.items.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: EmptyStateView(
                            icon: Icons.notifications_none_rounded,
                            title: isArabic
                                ? 'لا توجد إشعارات حتى الآن'
                                : 'No notifications yet',
                            subtitle: isArabic
                                ? 'سيظهر هنا أي تحديث جديد على المشاريع أو المهام أو الحضور فورياً.'
                                : 'Any project, task, site update, or attendance change will appear here live.',
                          ),
                        ),
                      )
                    : RefreshIndicator(
                        color: AppColors.primaryBlue,
                        onRefresh: () => ref
                            .read(notificationCenterProvider.notifier)
                            .fetchLatestList(),
                        child: ListView.separated(
                          controller: scrollCtrl,
                          padding: const EdgeInsets.all(14),
                          itemCount: state.items.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 9),
                          itemBuilder: (context, idx) {
                            final item = state.items[idx];
                            final accent = _colorForEvent(item.eventType);
                            final palette = AppColors.pillPalette(
                              accent,
                              isDark: isDark,
                            );
                            final dt =
                                DateTime.tryParse(item.createdAt)?.toLocal();
                            final timeLabel = dt != null
                                ? DateFormat('MM-dd · HH:mm').format(dt)
                                : '';

                            return AppCard(
                              onTap: () {
                                ref
                                    .read(notificationCenterProvider.notifier)
                                    .markAllRead();
                                Navigator.of(context).pop();
                                final route = item.flutterRoute;
                                if (route.startsWith('/projects/') ||
                                    route.startsWith('/chat/')) {
                                  context.push(route);
                                } else {
                                  context.go(route);
                                }
                              },
                              padding: const EdgeInsets.all(13),
                              backgroundColor: item.isRead
                                  ? AppColors.surface(isDark)
                                  : AppColors.pillPalette(
                                      AppColors.primaryBlue,
                                      isDark: isDark,
                                    ).bg.withValues(alpha: isDark ? 0.35 : 0.45),
                              borderColor: item.isRead
                                  ? AppColors.border(isDark)
                                  : AppColors.primaryBlue
                                      .withValues(alpha: 0.3),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    width: 36,
                                    height: 36,
                                    decoration: BoxDecoration(
                                      color: palette.bg,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Icon(
                                      _iconForEvent(item.eventType),
                                      size: 18,
                                      color: palette.text,
                                    ),
                                  ),
                                  const SizedBox(width: 11),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                item.localizedTitle(isArabic),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: 13.5,
                                                  fontWeight: FontWeight.w800,
                                                  color: AppColors.textPrimary(
                                                    isDark,
                                                  ),
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Text(
                                              timeLabel,
                                              style: TextStyle(
                                                fontSize: 11,
                                                color: muted,
                                                fontFeatures:
                                                    AppTheme.tabularNums,
                                              ),
                                            ),
                                          ],
                                        ),
                                        if (item
                                            .localizedBody(isArabic)
                                            .isNotEmpty) ...[
                                          const SizedBox(height: 4),
                                          Text(
                                            item.localizedBody(isArabic),
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 12.5,
                                              height: 1.4,
                                              color: muted,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
          ),
        ],
      ),
    );
  }
}
