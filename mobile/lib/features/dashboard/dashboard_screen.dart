import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/l10n/generated/app_localizations.dart';
import '../../core/l10n/l10n_helpers.dart';
import '../../core/models/domain_models.dart';
import '../../core/network/api_client.dart';
import '../../core/sync/sync_engine.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/connection_status_pill.dart';
import '../../core/widgets/shimmer_skeleton.dart';
import '../auth/auth_provider.dart';
import '../projects/photo_gallery_viewer.dart';
import '../projects/projects_provider.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  Future<void> _refresh(WidgetRef ref) async {
    await ref.read(syncEngineProvider.notifier).syncNow();
    ref.invalidate(projectsListProvider);
    ref.invalidate(teamUsersProvider);
    ref.invalidate(dashboardSummaryProvider);
    await ref.read(dashboardSummaryProvider.future);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final user = ref.watch(authProvider).user;
    final summaryAsync = ref.watch(dashboardSummaryProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final mutedColor =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(7),
              child: Image.asset(
                'assets/images/app_logo.png',
                width: 26,
                height: 26,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                l10n.appTitle,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: const [ConnectionStatusPill()],
      ),
      body: RefreshIndicator(
        color: AppColors.primaryBlue,
        onRefresh: () => _refresh(ref),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
          children: [
            // Calm Executive Greeting Header (Zero Loud Gradients)
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.dashboardGreeting(user?.displayName ?? ''),
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.3,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        user != null
                            ? '${L10nLabels.role(l10n, user.role)} • ${DateFormat('yyyy-MM-dd').format(DateTime.now())}'
                            : l10n.appSubtitle,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: mutedColor,
                          fontFeatures: AppTheme.tabularNums,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            summaryAsync.when(
              loading: () => const DashboardSkeleton(),
              error: (err, _) => Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      Text(l10n.errorGeneric),
                      const SizedBox(height: 10),
                      OutlinedButton(
                        onPressed: () => _refresh(ref),
                        child: Text(l10n.retry),
                      ),
                    ],
                  ),
                ),
              ),
              data: (summary) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 4 Crisp KPI Stat Cards
                  GridView.count(
                    crossAxisCount: 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    childAspectRatio: 1.52,
                    children: [
                      _ExecutiveKpiCard(
                        title: l10n.kpiActive,
                        value: '${summary.openProjectsCount}',
                        icon: Icons.folder_outlined,
                        accent: AppColors.primaryBlue,
                        onTap: () => context.go('/projects?filter=IN_PROGRESS'),
                      ),
                      _ExecutiveKpiCard(
                        title: l10n.kpiBlocked,
                        value: '${summary.blockedCount}',
                        icon: Icons.error_outline_rounded,
                        accent: AppColors.warning,
                        highlightBorder: summary.blockedCount > 0,
                        onTap: () => context.go('/projects?filter=BLOCKED'),
                      ),
                      _ExecutiveKpiCard(
                        title: l10n.kpiOverdue,
                        value: '${summary.overdueCount}',
                        icon: Icons.schedule_rounded,
                        accent: AppColors.danger,
                        highlightBorder: summary.overdueCount > 0,
                        onTap: () => context.go('/projects?filter=OVERDUE'),
                      ),
                      _ExecutiveKpiCard(
                        title: l10n.kpiPresence,
                        value:
                            '${summary.onDutyCount}/${summary.totalFieldMembers}',
                        icon: Icons.how_to_reg_outlined,
                        accent: AppColors.success,
                        onTap: () => context.go('/attendance'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),

                  // Clean Quick Action Bar
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        OutlinedButton.icon(
                          onPressed: () => context.go('/attendance'),
                          icon: const Icon(
                            Icons.fact_check_outlined,
                            size: 18,
                            color: AppColors.success,
                          ),
                          label: Text(l10n.actionDailyRoster),
                        ),
                        if (user?.canAccessReports ?? false) ...[
                          const SizedBox(width: 8),
                          OutlinedButton.icon(
                            onPressed: () => context.go('/reports'),
                            icon: const Icon(
                              Icons.description_outlined,
                              size: 18,
                              color: AppColors.primaryBlue,
                            ),
                            label: Text(l10n.actionDailySummary),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),

                  // Live Site Activity Feed
                  Text(
                    l10n.recentActivity,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (summary.recentUpdates.isEmpty)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(28),
                        child: Column(
                          children: [
                            Icon(
                              Icons.inbox_outlined,
                              size: 32,
                              color: mutedColor,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              l10n.noRecentActivity,
                              style: TextStyle(color: mutedColor, fontSize: 13),
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    ...summary.recentUpdates.map(
                      (u) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _ActivityFeedCard(update: u),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ExecutiveKpiCard extends StatelessWidget {
  const _ExecutiveKpiCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.accent,
    required this.onTap,
    this.highlightBorder = false,
  });

  final String title;
  final String value;
  final IconData icon;
  final Color accent;
  final VoidCallback onTap;
  final bool highlightBorder;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = AppColors.pillPalette(accent, isDark: isDark);
    final muted =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: highlightBorder
              ? accent.withValues(alpha: 0.45)
              : (isDark ? AppColors.darkBorder : AppColors.borderLight),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: muted,
                      ),
                    ),
                  ),
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: palette.bg,
                      borderRadius: BorderRadius.circular(7),
                    ),
                    child: Icon(icon, size: 15, color: palette.text),
                  ),
                ],
              ),
              Text(
                value,
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.5,
                  color: highlightBorder ? palette.text : null,
                  fontFeatures: AppTheme.tabularNums,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActivityFeedCard extends ConsumerWidget {
  const _ActivityFeedCard({required this.update});

  final ProjectUpdateModel update;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final api = ref.read(apiClientProvider);
    final dt = DateTime.tryParse(update.happenedAt)?.toLocal();
    final timeStr =
        dt != null ? DateFormat('MM-dd HH:mm').format(dt) : update.happenedAt;
    final typeColor = AppColors.forUpdateType(update.updateType);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push('/projects/${update.projectId}'),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: AppColors.softBlueTint,
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      userInitials(update.authorName),
                      style: const TextStyle(
                        color: AppColors.primaryBlue,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          update.authorName,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          '[${update.projectCode}] ${update.projectTitle}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.primaryBlue,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    timeStr,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: muted,
                      fontFeatures: AppTheme.tabularNums,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  StatusPill(
                    label: L10nLabels.updateType(l10n, update.updateType),
                    color: typeColor,
                  ),
                  SyncStatusBadge(syncStatus: update.syncStatus),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                update.description,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13.5, height: 1.45),
              ),
              if (update.photos.isNotEmpty) ...[
                const SizedBox(height: 10),
                SizedBox(
                  height: 60,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: update.photos.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (context, idx) {
                      final ph = update.photos[idx];
                      return GestureDetector(
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => PhotoGalleryViewer(
                              photos: update.photos,
                              initialIndex: idx,
                            ),
                          ),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: SizedBox(
                            width: 60,
                            height: 60,
                            child: ph.isLocalOnly && ph.localPath != null
                                ? Image.file(
                                    File(ph.localPath!),
                                    fit: BoxFit.cover,
                                  )
                                : CachedNetworkImage(
                                    imageUrl:
                                        api.resolveMediaUrl(ph.thumbnailUrl),
                                    fit: BoxFit.cover,
                                    placeholder: (_, __) =>
                                        const ShimmerBox(height: 60, width: 60),
                                    errorWidget: (_, __, ___) => const Icon(
                                      Icons.broken_image_outlined,
                                      size: 18,
                                    ),
                                  ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
