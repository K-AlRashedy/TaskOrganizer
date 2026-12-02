import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/config/app_constants.dart';
import '../../core/config/connection_manager.dart';
import '../../core/l10n/generated/app_localizations.dart';
import '../../core/l10n/l10n_helpers.dart';
import '../../core/models/domain_models.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/connection_status_pill.dart';
import '../../core/widgets/responsive_layout.dart';
import '../../core/widgets/shimmer_skeleton.dart';
import '../../core/widgets/ui_kit.dart';
import '../auth/auth_provider.dart';
import '../documents/project_documents_tab.dart';
import 'photo_gallery_viewer.dart';
import 'projects_provider.dart';

class ProjectDetailScreen extends ConsumerStatefulWidget {
  const ProjectDetailScreen({super.key, required this.projectId});

  final int projectId;

  @override
  ConsumerState<ProjectDetailScreen> createState() =>
      _ProjectDetailScreenState();
}

class _ProjectDetailScreenState extends ConsumerState<ProjectDetailScreen> {
  int _wideRightTab = 0; // 0 = Tasks, 1 = Site Log

  Future<void> _openLogUpdate() async {
    await context.push('/updates/new?projectId=${widget.projectId}');
    ref.invalidate(projectDetailProvider(widget.projectId));
    ref.invalidate(dashboardSummaryProvider);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final user = ref.watch(authProvider).user;
    final detailAsync = ref.watch(projectDetailProvider(widget.projectId));
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isWideWorkspace = MediaQuery.sizeOf(context).width >= 900;

    final titleWidget = detailAsync.maybeWhen(
      data: (bundle) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.subtle(isDark),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.border(isDark)),
            ),
            child: Text(
              bundle.project.code,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary(isDark),
                fontFeatures: AppTheme.tabularNums,
              ),
            ),
          ),
          if (isWideWorkspace) ...[
            const SizedBox(width: 12),
            Flexible(
              child: Text(
                bundle.project.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary(isDark),
                ),
              ),
            ),
          ],
        ],
      ),
      orElse: () => Text(l10n.projectsTitle),
    );

    if (isWideWorkspace) {
      return Scaffold(
        appBar: AppBar(
          title: titleWidget,
          actions: [
            if (user?.canLogUpdates ?? false)
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: SizedBox(
                  height: 38,
                  child: FilledButton.icon(
                    onPressed: _openLogUpdate,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 38),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                    ),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: Text(
                      l10n.actionLogUpdate,
                      style: const TextStyle(fontSize: 13),
                    ),
                  ),
                ),
              ),
            const ConnectionStatusPill(showAvatar: false),
          ],
        ),
        body: detailAsync.when(
          loading: () => const ShimmerSkeletonList(itemCount: 4),
          error: (_, __) => Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: EmptyStateView(
                  icon: Icons.cloud_off_rounded,
                  title: l10n.errorGeneric,
                  accent: AppColors.danger,
                  actionLabel: l10n.retry,
                  onAction: () =>
                      ref.invalidate(projectDetailProvider(widget.projectId)),
                ),
              ),
            ),
          ),
          data: (bundle) => AdaptiveContainer(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Start Panel: Executive Hero Overview, Progress, Blockers & Team
                Expanded(
                  flex: 5,
                  child: _OverviewTab(bundle: bundle, compactBottom: true),
                ),
                VerticalDivider(width: 1, color: AppColors.border(isDark)),
                // End Panel: Interactive Tasks Checklist & Site Log Timeline
                Expanded(
                  flex: 7,
                  child: Column(
                    children: [
                      Container(
                        color: AppColors.surface(isDark),
                        padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                        child: Row(
                          children: [
                            Expanded(
                              child: AppSegmentedControl<int>(
                                options: [
                                  (
                                    value: 0,
                                    label:
                                        '${l10n.tabTasks} (${bundle.tasks.length})',
                                  ),
                                  (
                                    value: 1,
                                    label:
                                        '${l10n.tabTimeline} (${bundle.updates.length})',
                                  ),
                                  (
                                    value: 2,
                                    label: l10n.tabDocuments,
                                  ),
                                ],
                                selected: _wideRightTab,
                                onChanged: (v) =>
                                    setState(() => _wideRightTab = v),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Divider(height: 1, color: AppColors.border(isDark)),
                      Expanded(
                        child: _wideRightTab == 0
                            ? _TasksTab(bundle: bundle, compactBottom: true)
                            : _wideRightTab == 1
                                ? _TimelineTab(
                                    bundle: bundle,
                                    compactBottom: true,
                                  )
                                : ProjectDocumentsTab(
                                    projectId: bundle.project.id,
                                    compactBottom: true,
                                  ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          title: titleWidget,
          actions: const [ConnectionStatusPill(showAvatar: false)],
          bottom: TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            labelColor: AppColors.primaryBlue,
            unselectedLabelColor: AppColors.textSecondary(isDark),
            indicatorColor: AppColors.primaryBlue,
            indicatorWeight: 2.5,
            dividerColor: Colors.transparent,
            labelStyle: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
            tabs: [
              Tab(text: l10n.tabOverview),
              Tab(text: l10n.tabTasks),
              Tab(text: l10n.tabTimeline),
              Tab(text: l10n.tabDocuments),
            ],
          ),
        ),
        floatingActionButton: (user?.canLogUpdates ?? false)
            ? Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primaryBlue.withValues(alpha: 0.28),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: FloatingActionButton.extended(
                  elevation: 0,
                  onPressed: _openLogUpdate,
                  icon: const Icon(Icons.add_rounded, size: 20),
                  label: Text(
                    l10n.actionLogUpdate,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13.5,
                    ),
                  ),
                ),
              )
            : null,
        body: detailAsync.when(
          loading: () => const ShimmerSkeletonList(itemCount: 4),
          error: (_, __) => Padding(
            padding: const EdgeInsets.all(20),
            child: EmptyStateView(
              icon: Icons.cloud_off_rounded,
              title: l10n.errorGeneric,
              accent: AppColors.danger,
              actionLabel: l10n.retry,
              onAction: () =>
                  ref.invalidate(projectDetailProvider(widget.projectId)),
            ),
          ),
          data: (bundle) => TabBarView(
            children: [
              _OverviewTab(bundle: bundle),
              _TasksTab(bundle: bundle),
              _TimelineTab(bundle: bundle),
              ProjectDocumentsTab(projectId: bundle.project.id),
            ],
          ),
        ),
      ),
    );
  }
}

class _OverviewTab extends ConsumerWidget {
  const _OverviewTab({required this.bundle, this.compactBottom = false});

  final ProjectDetailBundle bundle;
  final bool compactBottom;

  Future<void> _showStatusBottomSheet(
    BuildContext context,
    WidgetRef ref,
    ProjectModel project,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    String selectedStatus = project.status;
    final blockerCtrl = TextEditingController(text: project.blockerReason);

    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final isDark = Theme.of(ctx).brightness == Brightness.dark;
          final isBlockedStatus = selectedStatus == 'WAITING_PARTS' ||
              selectedStatus == 'WAITING_DECISION';
          return Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              14,
              20,
              MediaQuery.of(ctx).viewInsets.bottom + 24,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SheetHandle(),
                  const SizedBox(height: 16),
                  Text(
                    l10n.statusSwitcher,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: AppConstants.projectStatuses.map((s) {
                      final active = selectedStatus == s;
                      final col = AppColors.forProjectStatus(s);
                      return Material(
                        color: active ? col : AppColors.subtle(isDark),
                        shape: StadiumBorder(
                          side: BorderSide(
                            color: active
                                ? Colors.transparent
                                : AppColors.border(isDark),
                          ),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () =>
                              setModalState(() => selectedStatus = s),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 9,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 7,
                                  height: 7,
                                  decoration: BoxDecoration(
                                    color: active ? Colors.white : col,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 7),
                                Text(
                                  L10nLabels.projectStatus(l10n, s),
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: active
                                        ? Colors.white
                                        : AppColors.textPrimary(isDark),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  if (isBlockedStatus) ...[
                    const SizedBox(height: 14),
                    TextField(
                      controller: blockerCtrl,
                      maxLines: 3,
                      decoration: InputDecoration(
                        labelText: l10n.projectBlockerReasonLabel,
                        hintText: l10n.projectBlockerHint,
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  SizedBox(
                    height: 52,
                    child: FilledButton(
                      onPressed: () => Navigator.of(ctx).pop(true),
                      child: Text(l10n.save),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );

    if (confirmed == true) {
      try {
        await ref.read(projectsRepositoryProvider).updateProjectStatus(
              projectId: project.id,
              status: selectedStatus,
              blockerReason: blockerCtrl.text.trim(),
            );
        ref.invalidate(projectDetailProvider(project.id));
        ref.invalidate(projectsListProvider);
        ref.invalidate(dashboardSummaryProvider);
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(l10n.projectUpdatedSuccess)),
          );
        }
      } catch (_) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(l10n.errorGeneric)),
          );
        }
      }
    }
    blockerCtrl.dispose();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final user = ref.watch(authProvider).user;
    final conn = ref.watch(connectionManagerProvider);
    final p = bundle.project;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = AppColors.textSecondary(isDark);

    return RefreshIndicator(
      color: AppColors.primaryBlue,
      onRefresh: () async {
        ref.invalidate(projectDetailProvider(p.id));
        await ref.read(projectDetailProvider(p.id).future);
      },
      child: ListView(
        padding: EdgeInsets.fromLTRB(
          compactBottom ? 20 : 16,
          18,
          compactBottom ? 20 : 16,
          compactBottom ? 32 : 96,
        ),
        children: [
          // Executive Hero Project Card
          AppCard(
            startAccentColor: AppColors.forPriority(p.priority),
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 7,
                  runSpacing: 7,
                  children: [
                    StatusPill(
                      label: L10nLabels.projectStatus(l10n, p.status),
                      color: AppColors.forProjectStatus(p.status),
                    ),
                    StatusPill(
                      label: L10nLabels.priority(l10n, p.priority),
                      color: AppColors.forPriority(p.priority),
                    ),
                    StatusPill(
                      label: L10nLabels.category(l10n, p.category),
                      color: AppColors.muted,
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  p.title,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    height: 1.25,
                    letterSpacing: -0.35,
                    color: AppColors.textPrimary(isDark),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(Icons.place_outlined, size: 15, color: muted),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        p.location,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: muted,
                        ),
                      ),
                    ),
                  ],
                ),
                if (p.description.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    p.description,
                    style: TextStyle(
                      fontSize: 13.5,
                      height: 1.55,
                      color: AppColors.textPrimary(isDark),
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                Text(
                  l10n.progressLabel,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: muted,
                  ),
                ),
                const SizedBox(height: 6),
                SlimProgressBar(
                  percent: p.progressPercent,
                  height: 8,
                  color: p.status == 'COMPLETED'
                      ? AppColors.success
                      : (p.isBlocked
                          ? AppColors.warning
                          : AppColors.primaryBlue),
                ),
                if ((user?.canManageProjects ?? false) && conn.isOnline) ...[
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () => _showStatusBottomSheet(context, ref, p),
                      icon: const Icon(Icons.swap_horiz_rounded, size: 18),
                      label: Text(l10n.statusSwitcher),
                    ),
                  ),
                ],
              ],
            ),
          ),

          // Blocker Banner (if Waiting Parts / Waiting Decision)
          if (p.isBlocked) ...[
            const SizedBox(height: 12),
            AppCard(
              backgroundColor: isDark
                  ? AppColors.warning.withValues(alpha: 0.12)
                  : AppColors.warningBg,
              borderColor: AppColors.warning.withValues(alpha: 0.4),
              padding: const EdgeInsets.all(15),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.warning_amber_rounded,
                    size: 20,
                    color: AppColors.warning,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.blockerBannerTitle,
                          style: TextStyle(
                            color: isDark
                                ? const Color(0xFFFBBF24)
                                : AppColors.warningText,
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          p.blockerReason.isNotEmpty
                              ? p.blockerReason
                              : l10n.projectBlockerHint,
                          style: const TextStyle(fontSize: 13, height: 1.45),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],

          // Metadata & Assigned Team Bento Card
          const SizedBox(height: 12),
          AppCard(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _MetaTile(
                        icon: Icons.play_circle_outline_rounded,
                        label: l10n.startDateLabel,
                        value: p.startDate ?? '—',
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _MetaTile(
                        icon: Icons.event_outlined,
                        label: l10n.targetDateLabel,
                        value: p.targetDate ?? '—',
                        danger: p.isOverdue,
                      ),
                    ),
                  ],
                ),
                const Divider(height: 26),
                _MetaTile(
                  icon: Icons.engineering_outlined,
                  label: l10n.leadEngineerLabel,
                  value: p.leadEngineer?.displayName ?? '—',
                ),
                const SizedBox(height: 16),
                Text(
                  l10n.assignedTeamLabel,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: muted,
                  ),
                ),
                const SizedBox(height: 10),
                if (p.assignedMembers.isEmpty)
                  Text('—', style: TextStyle(color: muted))
                else
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: p.assignedMembers.map((m) {
                      return Container(
                        padding: const EdgeInsetsDirectional.fromSTEB(
                          5,
                          4,
                          11,
                          4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.subtle(isDark),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: AppColors.border(isDark)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            AvatarCircle(name: m.displayName, size: 22),
                            const SizedBox(width: 7),
                            Text(
                              m.displayName,
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MetaTile extends StatelessWidget {
  const _MetaTile({
    required this.icon,
    required this.label,
    required this.value,
    this.danger = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = AppColors.textSecondary(isDark);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          icon,
          size: 16,
          color: danger ? AppColors.danger : muted,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: muted,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: danger
                      ? (isDark
                          ? const Color(0xFFFB7185)
                          : AppColors.dangerText)
                      : AppColors.textPrimary(isDark),
                  fontFeatures: AppTheme.tabularNums,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _TasksTab extends ConsumerWidget {
  const _TasksTab({required this.bundle, this.compactBottom = false});

  final ProjectDetailBundle bundle;
  final bool compactBottom;

  Future<void> _showAddTaskBottomSheet(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final titleCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    String stage = 'INSTALLATION';
    int weight = 2;
    final selectedAssignees = <int>{};
    List<UserModel> teamUsers = [];
    try {
      teamUsers = await ref.read(teamUsersProvider.future);
    } catch (_) {}
    if (!context.mounted) return;

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            14,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SheetHandle(),
                const SizedBox(height: 16),
                Text(
                  l10n.addTaskButton,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: titleCtrl,
                  autofocus: true,
                  decoration: InputDecoration(
                    labelText: l10n.taskTitleLabel,
                    prefixIcon: const Icon(Icons.task_alt_rounded, size: 19),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: descCtrl,
                  maxLines: 2,
                  decoration: InputDecoration(
                    labelText: isAr
                        ? 'المطلوب تنفيذه / التفاصيل (اختياري)'
                        : 'Description / Instructions (optional)',
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: stage,
                  decoration: InputDecoration(labelText: l10n.taskStageLabel),
                  items: AppConstants.taskStages
                      .map((s) => DropdownMenuItem(
                            value: s,
                            child: Text(L10nLabels.taskStage(l10n, s)),
                          ))
                      .toList(),
                  onChanged: (v) => setModalState(() => stage = v!),
                ),
                if (teamUsers.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Text(
                    isAr
                        ? 'مين اللي هيقوم بالتاسك (المكلفين):'
                        : 'Assign to team members:',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: teamUsers.map((u) {
                      final isSel = selectedAssignees.contains(u.id);
                      return FilterChip(
                        label: Text(u.displayName),
                        selected: isSel,
                        onSelected: (v) => setModalState(() {
                          if (v) {
                            selectedAssignees.add(u.id);
                          } else {
                            selectedAssignees.remove(u.id);
                          }
                        }),
                      );
                    }).toList(),
                  ),
                ],
                const SizedBox(height: 12),
                Row(
                  children: [
                    Text(
                      '${l10n.taskWeightLabel}: ',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Expanded(
                      child: Slider(
                        value: weight.toDouble(),
                        min: 1,
                        max: 10,
                        divisions: 9,
                        label: '$weight',
                        onChanged: (v) =>
                            setModalState(() => weight = v.round()),
                      ),
                    ),
                    Text(
                      '$weight',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontFeatures: AppTheme.tabularNums,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                SizedBox(
                  height: 52,
                  child: FilledButton(
                    onPressed: () {
                      if (titleCtrl.text.trim().isNotEmpty) {
                        Navigator.of(ctx).pop(true);
                      }
                    },
                    child: Text(l10n.save),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (saved == true && titleCtrl.text.trim().isNotEmpty) {
      final online = await ref.read(projectsRepositoryProvider).createTask(
            projectId: bundle.project.id,
            title: titleCtrl.text,
            description: descCtrl.text,
            stage: stage,
            weight: weight,
            assignedToIds: selectedAssignees.toList(),
          );
      ref.invalidate(projectDetailProvider(bundle.project.id));
      ref.invalidate(projectsListProvider);
      if (context.mounted && !online) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.taskQueuedOffline)),
        );
      }
    }
    titleCtrl.dispose();
    descCtrl.dispose();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final user = ref.watch(authProvider).user;
    final tasks = bundle.tasks;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = AppColors.textSecondary(isDark);

    final grouped = <String, List<TaskModel>>{};
    for (final stage in AppConstants.taskStages) {
      final stageTasks = tasks.where((t) => t.stage == stage).toList();
      if (stageTasks.isNotEmpty) {
        grouped[stage] = stageTasks;
      }
    }

    return RefreshIndicator(
      color: AppColors.primaryBlue,
      onRefresh: () async {
        ref.invalidate(projectDetailProvider(bundle.project.id));
        await ref.read(projectDetailProvider(bundle.project.id).future);
      },
      child: ListView(
        padding: EdgeInsets.fromLTRB(
          compactBottom ? 20 : 16,
          18,
          compactBottom ? 20 : 16,
          compactBottom ? 32 : 96,
        ),
        children: [
          if (user?.canManageProjects ?? false)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: OutlinedButton.icon(
                onPressed: () => _showAddTaskBottomSheet(context, ref),
                icon: const Icon(
                  Icons.add_rounded,
                  size: 18,
                  color: AppColors.primaryBlue,
                ),
                label: Text(l10n.addTaskButton),
              ),
            ),
          if (grouped.isEmpty)
            EmptyStateView(
              icon: Icons.checklist_rounded,
              title: l10n.noTasksYet,
              actionLabel: (user?.canManageProjects ?? false)
                  ? l10n.addTaskButton
                  : null,
              onAction: (user?.canManageProjects ?? false)
                  ? () => _showAddTaskBottomSheet(context, ref)
                  : null,
            )
          else
            ...grouped.entries.map((entry) {
              final doneCount = entry.value.where((t) => t.isDone).length;
              return Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: AppCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Stage Header Strip
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 11,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.canvas(isDark),
                          border: Border(
                            bottom: BorderSide(color: AppColors.border(isDark)),
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 7,
                              height: 7,
                              decoration: const BoxDecoration(
                                color: AppColors.primaryBlue,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              L10nLabels.taskStage(l10n, entry.key),
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const Spacer(),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.surface(isDark),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: AppColors.border(isDark),
                                ),
                              ),
                              child: Text(
                                '$doneCount / ${entry.value.length}',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: muted,
                                  fontFeatures: AppTheme.tabularNums,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      // Custom Interactive Task Rows (Zero raw CheckboxListTile)
                      ...entry.value.asMap().entries.map((taskEntry) {
                        final idx = taskEntry.key;
                        final task = taskEntry.value;
                        final canToggle = (user?.canManageProjects ?? false) ||
                            ((user?.isTechnician ?? false) &&
                                (task.assignedTo.any((u) => u.id == user!.id) ||
                                    task.assignedTo.isEmpty));
                        final isAr =
                            Localizations.localeOf(context).languageCode ==
                                'ar';

                        return Column(
                          children: [
                            if (idx > 0)
                              Divider(
                                height: 1,
                                color: AppColors.border(isDark),
                              ),
                            InkWell(
                              onTap: canToggle
                                  ? () async {
                                      final synced = await ref
                                          .read(projectsRepositoryProvider)
                                          .toggleTaskStatus(task);
                                      ref.invalidate(projectDetailProvider(
                                          bundle.project.id));
                                      ref.invalidate(projectsListProvider);
                                      if (context.mounted && !synced) {
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                          SnackBar(
                                            content:
                                                Text(l10n.taskQueuedOffline),
                                          ),
                                        );
                                      }
                                    }
                                  : null,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 13,
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    // Custom Animated Check Box
                                    AnimatedContainer(
                                      duration:
                                          const Duration(milliseconds: 180),
                                      width: 22,
                                      height: 22,
                                      margin: const EdgeInsets.only(top: 1),
                                      decoration: BoxDecoration(
                                        color: task.isDone
                                            ? AppColors.success
                                            : Colors.transparent,
                                        borderRadius: BorderRadius.circular(7),
                                        border: Border.all(
                                          color: task.isDone
                                              ? AppColors.success
                                              : (canToggle
                                                  ? AppColors.muted
                                                      .withValues(alpha: 0.55)
                                                  : AppColors.border(isDark)),
                                          width: 1.8,
                                        ),
                                      ),
                                      child: task.isDone
                                          ? const Icon(
                                              Icons.check_rounded,
                                              size: 15,
                                              color: Colors.white,
                                            )
                                          : null,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            task.title,
                                            style: TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w600,
                                              decoration: task.isDone
                                                  ? TextDecoration.lineThrough
                                                  : null,
                                              color: task.isDone
                                                  ? muted
                                                  : AppColors.textPrimary(
                                                      isDark,
                                                    ),
                                            ),
                                          ),
                                          if (task.description.isNotEmpty) ...[
                                            const SizedBox(height: 4),
                                            Text(
                                              task.description,
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: muted,
                                              ),
                                            ),
                                          ],
                                          const SizedBox(height: 6),
                                          Wrap(
                                            spacing: 6,
                                            runSpacing: 5,
                                            children: [
                                              StatusPill(
                                                compact: true,
                                                label: L10nLabels.taskStatus(
                                                  l10n,
                                                  task.status,
                                                ),
                                                color: task.isDone
                                                    ? AppColors.success
                                                    : (task.status == 'BLOCKED'
                                                        ? AppColors.danger
                                                        : AppColors.muted),
                                              ),
                                              for (final assignee
                                                  in task.assignedTo)
                                                StatusPill(
                                                  compact: true,
                                                  label: assignee.displayName,
                                                  color: AppColors.primaryBlue,
                                                ),
                                              if (task.completedBy != null)
                                                StatusPill(
                                                  compact: true,
                                                  label: isAr
                                                      ? '✓ أنجزها: ${task.completedBy!.displayName}'
                                                      : '✓ Done by: ${task.completedBy!.displayName}',
                                                  color: AppColors.success,
                                                ),
                                              SyncStatusBadge(
                                                syncStatus: task.syncStatus,
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                    if ((user?.canManageProjects ?? false) &&
                                        task.id > 0)
                                      IconButton(
                                        icon: const Icon(
                                          Icons.person_add_alt_1_outlined,
                                          size: 19,
                                        ),
                                        tooltip: isAr
                                            ? 'تعيين فنيين للتاسك'
                                            : 'Assign members',
                                        visualDensity: VisualDensity.compact,
                                        onPressed: () async {
                                          final users = await ref.read(
                                            teamUsersProvider.future,
                                          );
                                          if (!context.mounted) return;
                                          final selected = task.assignedTo
                                              .map((u) => u.id)
                                              .toSet();
                                          final ok =
                                              await showModalBottomSheet<bool>(
                                            context: context,
                                            useSafeArea: true,
                                            builder: (ctx) => StatefulBuilder(
                                              builder: (ctx, setS) => Padding(
                                                padding:
                                                    const EdgeInsets.fromLTRB(
                                                  20,
                                                  14,
                                                  20,
                                                  24,
                                                ),
                                                child: Column(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.stretch,
                                                  children: [
                                                    const Center(
                                                      child: SheetHandle(),
                                                    ),
                                                    const SizedBox(height: 12),
                                                    Text(
                                                      isAr
                                                          ? 'تعيين المكلفين بالتاسك'
                                                          : 'Assign Team Members',
                                                      style: const TextStyle(
                                                        fontSize: 16,
                                                        fontWeight:
                                                            FontWeight.w800,
                                                      ),
                                                    ),
                                                    const SizedBox(height: 12),
                                                    Wrap(
                                                      spacing: 6,
                                                      runSpacing: 6,
                                                      children: users.map((u) {
                                                        return FilterChip(
                                                          label: Text(
                                                            u.displayName,
                                                          ),
                                                          selected: selected
                                                              .contains(u.id),
                                                          onSelected: (v) =>
                                                              setS(() {
                                                            if (v) {
                                                              selected
                                                                  .add(u.id);
                                                            } else {
                                                              selected
                                                                  .remove(u.id);
                                                            }
                                                          }),
                                                        );
                                                      }).toList(),
                                                    ),
                                                    const SizedBox(height: 16),
                                                    FilledButton(
                                                      onPressed: () =>
                                                          Navigator.pop(
                                                        ctx,
                                                        true,
                                                      ),
                                                      child: Text(l10n.save),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          );
                                          if (ok == true) {
                                            await ref
                                                .read(
                                                  projectsRepositoryProvider,
                                                )
                                                .assignTaskMembers(
                                                  task.id,
                                                  selected.toList(),
                                                );
                                            ref.invalidate(
                                              projectDetailProvider(
                                                bundle.project.id,
                                              ),
                                            );
                                          }
                                        },
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        );
                      }),
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}

class _TimelineTab extends ConsumerWidget {
  const _TimelineTab({required this.bundle, this.compactBottom = false});

  final ProjectDetailBundle bundle;
  final bool compactBottom;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final user = ref.watch(authProvider).user;

    return RefreshIndicator(
      color: AppColors.primaryBlue,
      onRefresh: () async {
        ref.invalidate(projectDetailProvider(bundle.project.id));
        await ref.read(projectDetailProvider(bundle.project.id).future);
      },
      child: bundle.updates.isEmpty
          ? ListView(
              padding: const EdgeInsets.all(20),
              children: [
                const SizedBox(height: 24),
                EmptyStateView(
                  icon: Icons.camera_alt_outlined,
                  title: l10n.noUpdatesYet,
                  actionLabel: (user?.canLogUpdates ?? false)
                      ? l10n.actionLogUpdate
                      : null,
                  onAction: (user?.canLogUpdates ?? false)
                      ? () => context
                          .push('/updates/new?projectId=${bundle.project.id}')
                      : null,
                ),
              ],
            )
          : ListView.separated(
              padding: EdgeInsets.fromLTRB(
                compactBottom ? 20 : 16,
                16,
                compactBottom ? 20 : 16,
                compactBottom ? 32 : 96,
              ),
              itemCount: bundle.updates.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (context, idx) => _TimelineUpdateCard(
                update: bundle.updates[idx],
                projectId: bundle.project.id,
              ),
            ),
    );
  }
}

class _TimelineUpdateCard extends ConsumerStatefulWidget {
  const _TimelineUpdateCard({
    required this.update,
    required this.projectId,
  });

  final ProjectUpdateModel update;
  final int projectId;

  @override
  ConsumerState<_TimelineUpdateCard> createState() =>
      _TimelineUpdateCardState();
}

class _TimelineUpdateCardState extends ConsumerState<_TimelineUpdateCard> {
  bool _showComments = false;
  bool _sendingComment = false;
  final _commentCtrl = TextEditingController();

  @override
  void dispose() {
    _commentCtrl.dispose();
    super.dispose();
  }

  Future<void> _sendComment() async {
    final text = _commentCtrl.text.trim();
    if (text.isEmpty) return;
    setState(() => _sendingComment = true);
    final l10n = AppLocalizations.of(context)!;
    try {
      final online = await ref.read(projectsRepositoryProvider).postComment(
            update: widget.update,
            body: text,
          );
      _commentCtrl.clear();
      ref.invalidate(projectDetailProvider(widget.projectId));
      if (mounted && !online) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.commentQueuedOffline)),
        );
      }
    } finally {
      if (mounted) setState(() => _sendingComment = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final api = ref.read(apiClientProvider);
    final u = widget.update;
    final dt = DateTime.tryParse(u.happenedAt)?.toLocal();
    final timeLabel =
        dt != null ? DateFormat('yyyy-MM-dd · HH:mm').format(dt) : u.happenedAt;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = AppColors.textSecondary(isDark);
    final currentUser = ref.watch(authProvider).user;
    final isAr = Localizations.localeOf(context).languageCode == 'ar';

    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AvatarCircle(name: u.authorName, size: 36),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      u.authorName,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                    Text(
                      u.editedByName != null
                          ? '$timeLabel · ${isAr ? "عُدّل بواسطة" : "Edited by"} ${u.editedByName}'
                          : timeLabel,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: muted,
                        fontFeatures: AppTheme.tabularNums,
                      ),
                    ),
                  ],
                ),
              ),
              StatusPill(
                compact: true,
                label: L10nLabels.updateType(l10n, u.updateType),
                color: AppColors.forUpdateType(u.updateType),
              ),
              if ((currentUser?.canEditUpdates ?? false) && u.id > 0)
                IconButton(
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  tooltip: isAr ? 'تعديل التحديث' : 'Edit Update',
                  visualDensity: VisualDensity.compact,
                  onPressed: () async {
                    final ctrl = TextEditingController(text: u.description);
                    final saved = await showDialog<String>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: Text(isAr ? 'تعديل نص التحديث' : 'Edit Update'),
                        content: TextField(
                          controller: ctrl,
                          maxLines: 5,
                          decoration: InputDecoration(
                            border: const OutlineInputBorder(),
                            hintText: isAr ? 'نص التحديث...' : 'Update text...',
                          ),
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(ctx),
                            child: Text(l10n.cancel),
                          ),
                          FilledButton(
                            onPressed: () =>
                                Navigator.pop(ctx, ctrl.text.trim()),
                            child: Text(l10n.save),
                          ),
                        ],
                      ),
                    );
                    if (saved != null && saved.isNotEmpty) {
                      try {
                        await ref
                            .read(projectsRepositoryProvider)
                            .editProjectUpdate(u.id, saved);
                        ref.invalidate(projectDetailProvider(widget.projectId));
                        ref.invalidate(dashboardSummaryProvider);
                      } catch (_) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(l10n.errorGeneric)),
                          );
                        }
                      }
                    }
                  },
                ),
              if ((currentUser?.canDeleteUpdates ?? false) && u.id > 0)
                IconButton(
                  icon: const Icon(
                    Icons.delete_outline_rounded,
                    size: 18,
                    color: AppColors.danger,
                  ),
                  tooltip: isAr ? 'حذف التحديث' : 'Delete Update',
                  visualDensity: VisualDensity.compact,
                  onPressed: () async {
                    final confirm = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: Text(isAr ? 'حذف التحديث؟' : 'Delete Update?'),
                        content: Text(
                          isAr
                              ? 'هل أنت متأكد من حذف هذا التحديث نهائياً؟'
                              : 'Permanently delete this update?',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(ctx, false),
                            child: Text(l10n.cancel),
                          ),
                          FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.danger,
                            ),
                            onPressed: () => Navigator.pop(ctx, true),
                            child: Text(isAr ? 'حذف' : 'Delete'),
                          ),
                        ],
                      ),
                    );
                    if (confirm == true) {
                      try {
                        await ref
                            .read(projectsRepositoryProvider)
                            .deleteProjectUpdate(u.id);
                        ref.invalidate(projectDetailProvider(widget.projectId));
                        ref.invalidate(dashboardSummaryProvider);
                      } catch (_) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(l10n.errorGeneric)),
                          );
                        }
                      }
                    }
                  },
                ),
            ],
          ),
          if (u.syncStatus != 'SYNCED') ...[
            const SizedBox(height: 8),
            SyncStatusBadge(syncStatus: u.syncStatus),
          ],
          if (u.locationNote.isNotEmpty) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(Icons.place_outlined, size: 14, color: muted),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    u.locationNote,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: muted,
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 11),
          Text(
            u.description,
            style: const TextStyle(fontSize: 14, height: 1.5),
          ),

          if (u.photos.isNotEmpty) ...[
            const SizedBox(height: 13),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: u.photos.length,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: MediaQuery.sizeOf(context).width >= 900 ? 4 : 3,
                crossAxisSpacing: 8,
                mainAxisSpacing: 8,
              ),
              itemBuilder: (context, idx) {
                final ph = u.photos[idx];
                return GestureDetector(
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => PhotoGalleryViewer(
                        photos: u.photos,
                        initialIndex: idx,
                      ),
                    ),
                  ),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: ph.isLocalOnly && ph.localPath != null
                            ? Image.file(
                                File(ph.localPath!),
                                fit: BoxFit.cover,
                              )
                            : CachedNetworkImage(
                                imageUrl: api.resolveMediaUrl(ph.thumbnailUrl),
                                fit: BoxFit.cover,
                                placeholder: (_, __) => const ShimmerBox(
                                  height: 90,
                                  borderRadius: 12,
                                ),
                                errorWidget: (_, __, ___) => const Icon(
                                  Icons.broken_image_outlined,
                                ),
                              ),
                      ),
                      PositionedDirectional(
                        start: 5,
                        bottom: 5,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2.5,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.72),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            L10nLabels.photoTag(l10n, ph.photoTag),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ],

          const Divider(height: 24),

          InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => setState(() => _showComments = !_showComments),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  const Icon(
                    Icons.chat_bubble_outline_rounded,
                    size: 16,
                    color: AppColors.primaryBlue,
                  ),
                  const SizedBox(width: 7),
                  Text(
                    l10n.commentsCount(u.comments.length),
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primaryBlue,
                    ),
                  ),
                  const Spacer(),
                  Icon(
                    _showComments
                        ? Icons.expand_less_rounded
                        : Icons.expand_more_rounded,
                    size: 19,
                    color: muted,
                  ),
                ],
              ),
            ),
          ),

          if (_showComments) ...[
            const SizedBox(height: 10),
            ...u.comments.map(
              (c) => Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: AppColors.canvas(isDark),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border(isDark)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        AvatarCircle(name: c.authorName, size: 22),
                        const SizedBox(width: 7),
                        Text(
                          c.authorName,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 12.5,
                          ),
                        ),
                        const Spacer(),
                        SyncStatusBadge(syncStatus: c.syncStatus),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      c.body,
                      style: const TextStyle(fontSize: 13, height: 1.4),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _commentCtrl,
                    decoration: InputDecoration(
                      hintText: l10n.writeCommentHint,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 46,
                  height: 46,
                  child: FilledButton(
                    onPressed: _sendingComment ? null : _sendComment,
                    style: FilledButton.styleFrom(
                      padding: EdgeInsets.zero,
                      minimumSize: const Size(46, 46),
                    ),
                    child: _sendingComment
                        ? const SizedBox(
                            width: 17,
                            height: 17,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.send_rounded, size: 18),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
