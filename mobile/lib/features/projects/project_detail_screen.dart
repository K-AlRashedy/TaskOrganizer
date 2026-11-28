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
import '../../core/widgets/shimmer_skeleton.dart';
import '../auth/auth_provider.dart';
import 'photo_gallery_viewer.dart';
import 'projects_provider.dart';

class ProjectDetailScreen extends ConsumerWidget {
  const ProjectDetailScreen({super.key, required this.projectId});

  final int projectId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final user = ref.watch(authProvider).user;
    final detailAsync = ref.watch(projectDetailProvider(projectId));

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: detailAsync.maybeWhen(
            data: (bundle) => Text(
              bundle.project.code,
              style: const TextStyle(fontFeatures: AppTheme.tabularNums),
            ),
            orElse: () => Text(l10n.projectsTitle),
          ),
          actions: const [ConnectionStatusPill(showAvatar: false)],
          bottom: TabBar(
            labelColor: AppColors.primaryBlue,
            indicatorColor: AppColors.primaryBlue,
            dividerColor: Colors.transparent,
            tabs: [
              Tab(text: l10n.tabOverview),
              Tab(text: l10n.tabTasks),
              Tab(text: l10n.tabTimeline),
            ],
          ),
        ),
        floatingActionButton: (user?.canLogUpdates ?? false)
            ? FloatingActionButton.extended(
                onPressed: () async {
                  await context.push('/updates/new?projectId=$projectId');
                  ref.invalidate(projectDetailProvider(projectId));
                  ref.invalidate(dashboardSummaryProvider);
                },
                icon: const Icon(Icons.add_rounded, size: 20),
                label: Text(l10n.actionLogUpdate),
              )
            : null,
        body: detailAsync.when(
          loading: () => const SkeletonCardList(itemCount: 4),
          error: (err, _) => Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(l10n.errorGeneric),
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: () =>
                      ref.invalidate(projectDetailProvider(projectId)),
                  child: Text(l10n.retry),
                ),
              ],
            ),
          ),
          data: (bundle) => TabBarView(
            children: [
              _OverviewTab(bundle: bundle),
              _TasksTab(bundle: bundle),
              _TimelineTab(bundle: bundle),
            ],
          ),
        ),
      ),
    );
  }
}

class _OverviewTab extends ConsumerWidget {
  const _OverviewTab({required this.bundle});

  final ProjectDetailBundle bundle;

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
          final isBlockedStatus = selectedStatus == 'WAITING_PARTS' ||
              selectedStatus == 'WAITING_DECISION';
          return Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              16,
              20,
              MediaQuery.of(ctx).viewInsets.bottom + 24,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.muted.withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    l10n.statusSwitcher,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: AppConstants.projectStatuses.map((s) {
                      final active = selectedStatus == s;
                      return ChoiceChip(
                        selected: active,
                        showCheckmark: false,
                        selectedColor: AppColors.primaryBlue,
                        label: Text(
                          L10nLabels.projectStatus(l10n, s),
                          style: TextStyle(
                            color: active ? Colors.white : null,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        onSelected: (_) =>
                            setModalState(() => selectedStatus = s),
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
                  const SizedBox(height: 18),
                  FilledButton(
                    onPressed: () => Navigator.of(ctx).pop(true),
                    child: Text(l10n.save),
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
    final muted =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(projectDetailProvider(p.id));
        await ref.read(projectDetailProvider(p.id).future);
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 92),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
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
                  const SizedBox(height: 12),
                  Text(
                    p.title,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.2,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    p.location,
                    style: TextStyle(fontSize: 13, color: muted),
                  ),
                  if (p.description.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(
                      p.description,
                      style: const TextStyle(fontSize: 14, height: 1.5),
                    ),
                  ],
                  const SizedBox(height: 18),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        l10n.progressLabel,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: muted,
                        ),
                      ),
                      Text(
                        '${p.progressPercent}%',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                          fontFeatures: AppTheme.tabularNums,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: LinearProgressIndicator(
                      value: p.progressPercent / 100.0,
                      minHeight: 7,
                      backgroundColor:
                          isDark ? AppColors.darkBorder : AppColors.lightSubtle,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        p.status == 'COMPLETED'
                            ? AppColors.success
                            : AppColors.primaryBlue,
                      ),
                    ),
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
          ),

          if (p.isBlocked) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: isDark
                    ? AppColors.warning.withValues(alpha: 0.12)
                    : AppColors.warningBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppColors.warning.withValues(alpha: 0.35),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.blockerBannerTitle,
                    style: TextStyle(
                      color: isDark
                          ? const Color(0xFFFBBF24)
                          : AppColors.warningText,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    p.blockerReason.isNotEmpty
                        ? p.blockerReason
                        : l10n.projectBlockerHint,
                    style: const TextStyle(fontSize: 13.5, height: 1.4),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _MetaItem(
                          label: l10n.startDateLabel,
                          value: p.startDate ?? '—',
                        ),
                      ),
                      Expanded(
                        child: _MetaItem(
                          label: l10n.targetDateLabel,
                          value: p.targetDate ?? '—',
                          danger: p.isOverdue,
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 24),
                  _MetaItem(
                    label: l10n.leadEngineerLabel,
                    value: p.leadEngineer?.displayName ?? '—',
                  ),
                  const SizedBox(height: 14),
                  Text(
                    l10n.assignedTeamLabel,
                    style: TextStyle(fontSize: 12, color: muted),
                  ),
                  const SizedBox(height: 8),
                  if (p.assignedMembers.isEmpty)
                    const Text('—')
                  else
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: p.assignedMembers
                          .map(
                            (m) => StatusPill(
                              label: m.displayName,
                              color: AppColors.muted,
                            ),
                          )
                          .toList(),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MetaItem extends StatelessWidget {
  const _MetaItem({
    required this.label,
    required this.value,
    this.danger = false,
  });

  final String label;
  final String value;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: isDark
                ? AppColors.darkTextSecondary
                : AppColors.lightTextSecondary,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            color: danger ? AppColors.dangerText : null,
            fontFeatures: AppTheme.tabularNums,
          ),
        ),
      ],
    );
  }
}

class _TasksTab extends ConsumerWidget {
  const _TasksTab({required this.bundle});

  final ProjectDetailBundle bundle;

  Future<void> _showAddTaskBottomSheet(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final titleCtrl = TextEditingController();
    String stage = 'INSTALLATION';
    int weight = 2;

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            16,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.muted.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  l10n.addTaskButton,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: titleCtrl,
                  autofocus: true,
                  decoration: InputDecoration(labelText: l10n.taskTitleLabel),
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
                const SizedBox(height: 12),
                Row(
                  children: [
                    Text('${l10n.taskWeightLabel}: '),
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
                        fontWeight: FontWeight.w700,
                        fontFeatures: AppTheme.tabularNums,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                FilledButton(
                  onPressed: () {
                    if (titleCtrl.text.trim().isNotEmpty) {
                      Navigator.of(ctx).pop(true);
                    }
                  },
                  child: Text(l10n.save),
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
            stage: stage,
            weight: weight,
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
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final user = ref.watch(authProvider).user;
    final tasks = bundle.tasks;

    final grouped = <String, List<TaskModel>>{};
    for (final stage in AppConstants.taskStages) {
      final stageTasks = tasks.where((t) => t.stage == stage).toList();
      if (stageTasks.isNotEmpty) {
        grouped[stage] = stageTasks;
      }
    }

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(projectDetailProvider(bundle.project.id));
        await ref.read(projectDetailProvider(bundle.project.id).future);
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 92),
        children: [
          if (user?.canManageProjects ?? false)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: OutlinedButton.icon(
                onPressed: () => _showAddTaskBottomSheet(context, ref),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: Text(l10n.addTaskButton),
              ),
            ),
          if (grouped.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Center(child: Text(l10n.noTasksYet)),
              ),
            )
          else
            ...grouped.entries.map(
              (entry) => Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Card(
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        color: Theme.of(context).brightness == Brightness.dark
                            ? AppColors.darkCanvas
                            : AppColors.lightCanvas,
                        child: Text(
                          L10nLabels.taskStage(l10n, entry.key),
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      ...entry.value.map((task) {
                        final canToggle = (user?.canManageProjects ?? false) ||
                            ((user?.isTechnician ?? false) &&
                                task.assignedTo.any((u) => u.id == user!.id));
                        return CheckboxListTile(
                          value: task.isDone,
                          activeColor: AppColors.success,
                          controlAffinity: ListTileControlAffinity.leading,
                          onChanged: canToggle
                              ? (_) async {
                                  final synced = await ref
                                      .read(projectsRepositoryProvider)
                                      .toggleTaskStatus(task);
                                  ref.invalidate(
                                      projectDetailProvider(bundle.project.id));
                                  ref.invalidate(projectsListProvider);
                                  if (context.mounted && !synced) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                          content: Text(l10n.taskQueuedOffline)),
                                    );
                                  }
                                }
                              : null,
                          title: Text(
                            task.title,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              decoration: task.isDone
                                  ? TextDecoration.lineThrough
                                  : null,
                            ),
                          ),
                          subtitle: Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              children: [
                                StatusPill(
                                  label:
                                      L10nLabels.taskStatus(l10n, task.status),
                                  color: task.isDone
                                      ? AppColors.success
                                      : (task.status == 'BLOCKED'
                                          ? AppColors.danger
                                          : AppColors.muted),
                                ),
                                SyncStatusBadge(syncStatus: task.syncStatus),
                              ],
                            ),
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _TimelineTab extends ConsumerWidget {
  const _TimelineTab({required this.bundle});

  final ProjectDetailBundle bundle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(projectDetailProvider(bundle.project.id));
        await ref.read(projectDetailProvider(bundle.project.id).future);
      },
      child: bundle.updates.isEmpty
          ? ListView(
              children: [
                const SizedBox(height: 80),
                Center(child: Text(l10n.noUpdatesYet)),
              ],
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 92),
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
        dt != null ? DateFormat('yyyy-MM-dd HH:mm').format(dt) : u.happenedAt;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: const BoxDecoration(
                    color: AppColors.softBlueTint,
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    userInitials(u.authorName),
                    style: const TextStyle(
                      color: AppColors.primaryBlue,
                      fontWeight: FontWeight.w700,
                      fontSize: 11,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        u.authorName,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13.5,
                        ),
                      ),
                      Text(
                        timeLabel,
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
                  label: L10nLabels.updateType(l10n, u.updateType),
                  color: AppColors.forUpdateType(u.updateType),
                ),
              ],
            ),
            if (u.syncStatus != 'SYNCED') ...[
              const SizedBox(height: 6),
              SyncStatusBadge(syncStatus: u.syncStatus),
            ],
            if (u.locationNote.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                u.locationNote,
                style: TextStyle(fontSize: 12, color: muted),
              ),
            ],
            const SizedBox(height: 10),
            Text(
              u.description,
              style: const TextStyle(fontSize: 14, height: 1.48),
            ),

            if (u.photos.isNotEmpty) ...[
              const SizedBox(height: 12),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: u.photos.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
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
                          borderRadius: BorderRadius.circular(10),
                          child: ph.isLocalOnly && ph.localPath != null
                              ? Image.file(
                                  File(ph.localPath!),
                                  fit: BoxFit.cover,
                                )
                              : CachedNetworkImage(
                                  imageUrl:
                                      api.resolveMediaUrl(ph.thumbnailUrl),
                                  fit: BoxFit.cover,
                                  placeholder: (_, __) => const ShimmerBox(
                                    height: 80,
                                    borderRadius: 10,
                                  ),
                                  errorWidget: (_, __, ___) => const Icon(
                                    Icons.broken_image_outlined,
                                  ),
                                ),
                        ),
                        PositionedDirectional(
                          start: 4,
                          bottom: 4,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.72),
                              borderRadius: BorderRadius.circular(99),
                            ),
                            child: Text(
                              L10nLabels.photoTag(l10n, ph.photoTag),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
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

            const Divider(height: 22),

            InkWell(
              onTap: () => setState(() => _showComments = !_showComments),
              child: Row(
                children: [
                  const Icon(
                    Icons.chat_bubble_outline_rounded,
                    size: 16,
                    color: AppColors.primaryBlue,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    l10n.commentsCount(u.comments.length),
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primaryBlue,
                    ),
                  ),
                  const Spacer(),
                  Icon(
                    _showComments
                        ? Icons.expand_less_rounded
                        : Icons.expand_more_rounded,
                    size: 18,
                    color: muted,
                  ),
                ],
              ),
            ),

            if (_showComments) ...[
              const SizedBox(height: 10),
              ...u.comments.map(
                (c) => Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.darkCanvas : AppColors.lightCanvas,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: isDark ? AppColors.darkBorder : AppColors.borderLight,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            c.authorName,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 12,
                            ),
                          ),
                          const Spacer(),
                          SyncStatusBadge(syncStatus: c.syncStatus),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(c.body, style: const TextStyle(fontSize: 13)),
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
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: _sendingComment ? null : _sendComment,
                    style: IconButton.styleFrom(
                      backgroundColor: AppColors.primaryBlue,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(44, 44),
                    ),
                    icon: _sendingComment
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.send_rounded, size: 17),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
