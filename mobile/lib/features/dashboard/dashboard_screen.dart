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
import '../../core/widgets/responsive_layout.dart';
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
    final projectsAsync = ref.watch(projectsListProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = AppColors.textSecondary(isDark);
    final isTabletOrWider = AppBreakpoints.isTabletOrWider(context);
    final useTwoCols = AppBreakpoints.useTwoColumnContent(context);

    final quickActions = [
      _QuickActionPill(
        icon: Icons.folder_open_rounded,
        label: l10n.navProjects,
        accent: AppColors.primaryBlue,
        onTap: () => context.go('/projects'),
      ),
      _QuickActionPill(
        icon: Icons.assignment_ind_rounded,
        label: Localizations.localeOf(context).languageCode == 'ar'
            ? 'المهام الخاصة'
            : 'My Tasks',
        accent: AppColors.primaryBlue,
        onTap: () => context.push('/my-tasks'),
      ),
      _QuickActionPill(
        icon: Icons.bolt_rounded,
        label: Localizations.localeOf(context).languageCode == 'ar'
            ? 'المهام الجانبية'
            : 'Side Tasks',
        accent: AppColors.warning,
        onTap: () => context.push('/side-tasks'),
      ),
      _QuickActionPill(
        icon: Icons.fact_check_rounded,
        label: l10n.actionDailyRoster,
        accent: AppColors.success,
        onTap: () => context.go('/attendance'),
      ),
      if (user?.canAccessReports ?? false)
        _QuickActionPill(
          icon: Icons.summarize_rounded,
          label: l10n.actionDailySummary,
          accent: AppColors.indigo,
          onTap: () => context.go('/reports'),
        ),
      if (!isTabletOrWider)
        _QuickActionPill(
          icon: Icons.tune_rounded,
          label: l10n.navSettings,
          accent: AppColors.muted,
          onTap: () => context.push('/settings'),
        ),
    ];

    return Scaffold(
      appBar: AppBar(
        titleSpacing: isTabletOrWider ? 24 : 14,
        title: isTabletOrWider
            ? Text(
                l10n.navDashboard,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              )
            : Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.asset(
                      'assets/images/app_logo.png',
                      width: 26,
                      height: 26,
                      fit: BoxFit.cover,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      l10n.appTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
        actions: [
          ConnectionStatusPill(showAvatar: !isTabletOrWider),
        ],
      ),
      body: RefreshIndicator(
        color: AppColors.primaryBlue,
        onRefresh: () => _refresh(ref),
        child: ListView(
          padding: AppBreakpoints.pagePadding(context),
          children: [
            AdaptiveContainer(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Executive Header Row (Greeting + Quick Actions aligned on Tablet/Wide)
                  if (useTwoCols)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: _GreetingHeader(
                            l10n: l10n,
                            user: user,
                            isDark: isDark,
                            muted: muted,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: quickActions,
                        ),
                      ],
                    )
                  else
                    _GreetingHeader(
                      l10n: l10n,
                      user: user,
                      isDark: isDark,
                      muted: muted,
                    ),

                  SizedBox(height: isTabletOrWider ? 22 : 18),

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

                      final kpiCards = [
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
                              '${summary.onDutyCount} / ${summary.totalFieldMembers}',
                          icon: Icons.groups_rounded,
                          accent: AppColors.success,
                          progress: presenceRatio,
                          ltrValue: true,
                          onTap: () => context.go('/attendance'),
                        ),
                      ];

                      final activeProjects = (projectsAsync.valueOrNull ?? const <ProjectModel>[])
                          .where((p) =>
                              p.status != 'COMPLETED' &&
                              p.status != 'CANCELLED')
                          .take(6)
                          .toList();

                      final activityColumn = Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SectionHeader(
                            title: l10n.recentActivity,
                            count: summary.recentUpdates.length,
                          ),
                          const SizedBox(height: 12),
                          if (summary.recentUpdates.isEmpty)
                            EmptyStateView(
                              icon: Icons.bolt_rounded,
                              title: l10n.noRecentActivity,
                              subtitle: l10n.pullToRefresh,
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

                      final projectsColumn = Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SectionHeader(
                            title: l10n.projectsTitle,
                            count: activeProjects.length,
                            trailing: TextButton(
                              onPressed: () => context.go('/projects'),
                              child: Text(
                                l10n.filterAll,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12.5,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          if (activeProjects.isEmpty)
                            EmptyStateView(
                              icon: Icons.folder_open_outlined,
                              title: l10n.noProjectsFound,
                              actionLabel: (user?.canManageProjects ?? false)
                                  ? l10n.actionNewProject
                                  : null,
                              onAction: (user?.canManageProjects ?? false)
                                  ? () => context.go('/projects')
                                  : null,
                            )
                          else
                            ...activeProjects.map(
                              (p) => Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: _DashboardProjectMiniCard(project: p),
                              ),
                            ),
                        ],
                      );

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // ADAPTIVE KPI ROW: 4 crisp cards in 1 row on Tablet/Wide, 2x2 fixed-height on Phone!
                          GridView.builder(
                            itemCount: kpiCards.length,
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            gridDelegate:
                                SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: isTabletOrWider ? 4 : 2,
                              crossAxisSpacing: 14,
                              mainAxisSpacing: 14,
                              mainAxisExtent: 132,
                            ),
                            itemBuilder: (_, i) => kpiCards[i],
                          ),

                          if (!useTwoCols) ...[
                            const SizedBox(height: 16),
                            SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: [
                                  for (var i = 0; i < quickActions.length; i++) ...[
                                    if (i > 0) const SizedBox(width: 8),
                                    quickActions[i],
                                  ],
                                ],
                              ),
                            ),
                          ],

                          const SizedBox(height: 24),

                          // ADAPTIVE CONTENT: 2-Column Bento (Active Projects + Live Activity) on Wide Tablet!
                          if (useTwoCols)
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(flex: 7, child: projectsColumn),
                                const SizedBox(width: 20),
                                Expanded(flex: 5, child: activityColumn),
                              ],
                            )
                          else
                            activityColumn,
                        ],
                      );
                    },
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

class _GreetingHeader extends StatelessWidget {
  const _GreetingHeader({
    required this.l10n,
    required this.user,
    required this.isDark,
    required this.muted,
  });

  final AppLocalizations l10n;
  final UserModel? user;
  final bool isDark;
  final Color muted;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4.5),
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
                  L10nLabels.role(l10n, user!.role),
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
            fontSize: AppBreakpoints.isTabletOrWider(context) ? 25 : 22,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.4,
            color: AppColors.textPrimary(isDark),
          ),
        ),
      ],
    );
  }
}

class _DashboardProjectMiniCard extends StatelessWidget {
  const _DashboardProjectMiniCard({required this.project});

  final ProjectModel project;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = AppColors.textSecondary(isDark);
    final priorityColor = AppColors.forPriority(project.priority);

    return AppCard(
      onTap: () => context.push('/projects/${project.id}'),
      startAccentColor: priorityColor,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.subtle(isDark),
                  borderRadius: BorderRadius.circular(7),
                ),
                child: Text(
                  project.code,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: muted,
                    fontFeatures: AppTheme.tabularNums,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              StatusPill(
                compact: true,
                label: L10nLabels.projectStatus(l10n, project.status),
                color: AppColors.forProjectStatus(project.status),
              ),
              const Spacer(),
              if (project.targetDate != null)
                Text(
                  project.targetDate!,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight:
                        project.isOverdue ? FontWeight.w700 : FontWeight.w600,
                    color: project.isOverdue ? AppColors.danger : muted,
                    fontFeatures: AppTheme.tabularNums,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            project.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary(isDark),
            ),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Icon(Icons.place_outlined, size: 13.5, color: muted),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  project.location,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12.5, color: muted),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SlimProgressBar(
            percent: project.progressPercent,
            color: project.isBlocked
                ? AppColors.warning
                : AppColors.primaryBlue,
          ),
        ],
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
  });

  final IconData icon;
  final String label;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = AppColors.pillPalette(accent, isDark: isDark);

    return Material(
      color: AppColors.surface(isDark),
      shape: StadiumBorder(
        side: BorderSide(color: AppColors.border(isDark)),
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
                  color: palette.bg,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 13.5, color: palette.text),
              ),
              const SizedBox(width: 8),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary(isDark),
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
