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
import '../../core/widgets/ui_kit.dart';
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
    final muted = AppColors.textSecondary(isDark);

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(9),
              child: Image.asset(
                'assets/images/app_logo.png',
                width: 28,
                height: 28,
                fit: BoxFit.cover,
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
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 96),
          children: [
            // Personalized Executive Header
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4.5),
                  decoration: BoxDecoration(
                    color: AppColors.surface(isDark),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: AppColors.border(isDark)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.calendar_today_rounded,
                        size: 12,
                        color: AppColors.primaryBlue,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        DateFormat('EEE, yyyy-MM-dd').format(DateTime.now()),
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: muted,
                          fontFeatures: AppTheme.tabularNums,
                        ),
                      ),
                      if (user != null) ...[
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: Text('·', style: TextStyle(color: muted)),
                        ),
                        Text(
                          L10nLabels.role(l10n, user.role),
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primaryBlue,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  l10n.dashboardGreeting(user?.displayName ?? ''),
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.4,
                    color: AppColors.textPrimary(isDark),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),

            summaryAsync.when(
              loading: () => const DashboardSkeleton(),
              error: (_, __) => EmptyStateView(
                icon: Icons.cloud_off_rounded,
                title: l10n.errorGeneric,
                accent: AppColors.danger,
                actionLabel: l10n.retry,
                onAction: () => _refresh(ref),
              ),
              data: (summary) {
                final presenceRatio = summary.totalFieldMembers > 0
                    ? summary.onDutyCount / summary.totalFieldMembers
                    : 0.0;

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 2x2 Bento KPI Grid
                    GridView.count(
                      crossAxisCount: 2,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                      childAspectRatio: 1.32,
                      children: [
                        KpiBentoCard(
                          title: l10n.kpiActive,
                          value: '${summary.openProjectsCount}',
                          icon: Icons.folder_copy_rounded,
                          accent: AppColors.primaryBlue,
                          onTap: () =>
                              context.go('/projects?filter=IN_PROGRESS'),
                        ),
                        KpiBentoCard(
                          title: l10n.kpiBlocked,
                          value: '${summary.blockedCount}',
                          icon: Icons.warning_amber_rounded,
                          accent: AppColors.warning,
                          highlightBorder: summary.blockedCount > 0,
                          onTap: () => context.go('/projects?filter=BLOCKED'),
                        ),
                        KpiBentoCard(
                          title: l10n.kpiOverdue,
                          value: '${summary.overdueCount}',
                          icon: Icons.schedule_rounded,
                          accent: AppColors.danger,
                          highlightBorder: summary.overdueCount > 0,
                          onTap: () => context.go('/projects?filter=OVERDUE'),
                        ),
                        KpiBentoCard(
                          title: l10n.kpiPresence,
                          value:
                              '${summary.onDutyCount}/${summary.totalFieldMembers}',
                          icon: Icons.groups_rounded,
                          accent: AppColors.success,
                          progress: presenceRatio,
                          onTap: () => context.go('/attendance'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),

                    // Horizontal Quick Action Pills
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          if (user?.canLogUpdates ?? false) ...[
                            _QuickActionPill(
                              icon: Icons.add_a_photo_rounded,
                              label: l10n.actionLogUpdate,
                              accent: AppColors.primaryBlue,
                              filled: true,
                              onTap: () => context.push('/updates/new'),
                            ),
                            const SizedBox(width: 8),
                          ],
                          _QuickActionPill(
                            icon: Icons.fact_check_rounded,
                            label: l10n.actionDailyRoster,
                            accent: AppColors.success,
                            onTap: () => context.go('/attendance'),
                          ),
                          if (user?.canAccessReports ?? false) ...[
                            const SizedBox(width: 8),
                            _QuickActionPill(
                              icon: Icons.summarize_rounded,
                              label: l10n.actionDailySummary,
                              accent: AppColors.indigo,
                              onTap: () => context.go('/reports'),
                            ),
                          ],
                          const SizedBox(width: 8),
                          _QuickActionPill(
                            icon: Icons.folder_open_rounded,
                            label: l10n.navProjects,
                            accent: AppColors.muted,
                            onTap: () => context.go('/projects'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Live Site Activity Section
                    SectionHeader(
                      title: l10n.recentActivity,
                      count: summary.recentUpdates.length,
                    ),
                    const SizedBox(height: 12),

                    if (summary.recentUpdates.isEmpty)
                      EmptyStateView(
                        icon: Icons.bolt_rounded,
                        title: l10n.noRecentActivity,
                        actionLabel: (user?.canLogUpdates ?? false)
                            ? l10n.actionLogUpdate
                            : null,
                        onAction: (user?.canLogUpdates ?? false)
                            ? () => context.push('/updates/new')
                            : null,
                      )
                    else
                      ...summary.recentUpdates.map(
                        (u) => Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: _TimelineFeedCard(update: u),
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickActionPill extends StatelessWidget {
  const _QuickActionPill({
    required this.icon,
    required this.label,
    required this.accent,
    required this.onTap,
    this.filled = false,
  });

  final IconData icon;
  final String label;
  final Color accent;
  final VoidCallback onTap;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = AppColors.pillPalette(accent, isDark: isDark);

    return Material(
      color: filled ? AppColors.primaryBlue : AppColors.surface(isDark),
      shape: StadiumBorder(
        side: BorderSide(
          color: filled ? AppColors.primaryBlue : AppColors.border(isDark),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: filled
                      ? Colors.white.withValues(alpha: 0.2)
                      : palette.bg,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  icon,
                  size: 13.5,
                  color: filled ? Colors.white : palette.text,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: filled ? Colors.white : AppColors.textPrimary(isDark),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TimelineFeedCard extends ConsumerWidget {
  const _TimelineFeedCard({required this.update});

  final ProjectUpdateModel update;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final api = ref.read(apiClientProvider);
    final dt = DateTime.tryParse(update.happenedAt)?.toLocal();
    final timeStr =
        dt != null ? DateFormat('MM-dd · HH:mm').format(dt) : update.happenedAt;
    final typeColor = AppColors.forUpdateType(update.updateType);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = AppColors.textSecondary(isDark);

    return AppCard(
      onTap: () => context.push('/projects/${update.projectId}'),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AvatarCircle(name: update.authorName, size: 36),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      update.authorName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary(isDark),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '[${update.projectCode}] ${update.projectTitle}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.primaryBlue,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                timeStr,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: muted,
                  fontFeatures: AppTheme.tabularNums,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              StatusPill(
                label: L10nLabels.updateType(l10n, update.updateType),
                color: typeColor,
                compact: true,
              ),
              if (update.locationNote.isNotEmpty)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.place_outlined, size: 13, color: muted),
                    const SizedBox(width: 3),
                    Text(
                      update.locationNote,
                      style: TextStyle(fontSize: 12, color: muted),
                    ),
                  ],
                ),
              SyncStatusBadge(syncStatus: update.syncStatus),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            update.description,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13.5,
              height: 1.5,
              color: AppColors.textPrimary(isDark),
            ),
          ),
          if (update.photos.isNotEmpty) ...[
            const SizedBox(height: 12),
            SizedBox(
              height: 66,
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
                    child: Container(
                      width: 66,
                      height: 66,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.border(isDark)),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: ph.isLocalOnly && ph.localPath != null
                          ? Image.file(
                              File(ph.localPath!),
                              fit: BoxFit.cover,
                            )
                          : CachedNetworkImage(
                              imageUrl: api.resolveMediaUrl(ph.thumbnailUrl),
                              fit: BoxFit.cover,
                              placeholder: (_, __) => const ShimmerBox(
                                height: 66,
                                width: 66,
                                borderRadius: 12,
                              ),
                              errorWidget: (_, __, ___) => Icon(
                                Icons.broken_image_outlined,
                                size: 20,
                                color: muted,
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
    );
  }
}
