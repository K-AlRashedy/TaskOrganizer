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
            data: (bundle) => Text(bundle.project.code),
            orElse: () => Text(l10n.projectsTitle),
          ),
          actions: const [ConnectionStatusPill()],
          bottom: TabBar(
            labelColor: AppColors.primaryBlue,
            indicatorColor: AppColors.primaryBlue,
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
                backgroundColor: AppColors.primaryBlue,
                foregroundColor: Colors.white,
                icon: const Icon(Icons.add_a_photo_rounded),
                label: Text(l10n.actionLogUpdate),
              )
            : null,
        body: detailAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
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

  Future<void> _showStatusSwitcher(
    BuildContext context,
    WidgetRef ref,
    ProjectModel project,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    String selectedStatus = project.status;
    final blockerCtrl = TextEditingController(text: project.blockerReason);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final isBlockedStatus = selectedStatus == 'WAITING_PARTS' ||
              selectedStatus == 'WAITING_DECISION';
          return AlertDialog(
            title: Text(l10n.statusSwitcher),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: selectedStatus,
                    items: AppConstants.projectStatuses
                        .map((s) => DropdownMenuItem(
                              value: s,
                              child: Text(L10nLabels.projectStatus(l10n, s)),
                            ))
                        .toList(),
                    onChanged: (v) => setModalState(() => selectedStatus = v!),
                  ),
                  if (isBlockedStatus) ...[
                    const SizedBox(height: 12),
                    TextField(
                      controller: blockerCtrl,
                      maxLines: 3,
                      decoration: InputDecoration(
                        labelText: l10n.projectBlockerReasonLabel,
                        hintText: l10n.projectBlockerHint,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: Text(l10n.cancel),
              ),
              FilledButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                child: Text(l10n.save),
              ),
            ],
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
    final statusColor = AppColors.forProjectStatus(p.status);
    final priorityColor = AppColors.forPriority(p.priority);

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(projectDetailProvider(p.id));
        await ref.read(projectDetailProvider(p.id).future);
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 90),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      StatusPill(
                        label: L10nLabels.projectStatus(l10n, p.status),
                        color: statusColor,
                      ),
                      StatusPill(
                        label: L10nLabels.priority(l10n, p.priority),
                        color: priorityColor,
                      ),
                      StatusPill(
                        label: L10nLabels.category(l10n, p.category),
                        color: AppColors.skyBlue,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    p.title,
                    style: Theme.of(context)
                        .textTheme
                        .titleLarge
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(
                        Icons.location_on_rounded,
                        size: 18,
                        color: AppColors.primaryBlue,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          p.location,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                  if (p.description.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(
                      p.description,
                      style: const TextStyle(height: 1.45, fontSize: 14),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        l10n.progressLabel,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        '${p.progressPercent}%',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                          color: AppColors.primaryBlue,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: LinearProgressIndicator(
                      value: p.progressPercent / 100.0,
                      minHeight: 10,
                      backgroundColor:
                          AppColors.primaryBlue.withValues(alpha: 0.14),
                      valueColor: AlwaysStoppedAnimation<Color>(
                        p.status == 'COMPLETED'
                            ? AppColors.success
                            : AppColors.royalBlue,
                      ),
                    ),
                  ),
                  if ((user?.canManageProjects ?? false) && conn.isOnline) ...[
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () => _showStatusSwitcher(context, ref, p),
                        icon: const Icon(Icons.swap_horiz_rounded),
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
                color: AppColors.warning.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: AppColors.warning.withValues(alpha: 0.45),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.warning_amber_rounded,
                        color: AppColors.warning,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        l10n.blockerBannerTitle,
                        style: const TextStyle(
                          color: AppColors.warning,
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    p.blockerReason.isNotEmpty
                        ? p.blockerReason
                        : l10n.projectBlockerHint,
                    style: const TextStyle(fontSize: 14, height: 1.4),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _MetaTile(
                          icon: Icons.play_circle_outline_rounded,
                          label: l10n.startDateLabel,
                          value: p.startDate ?? '-',
                        ),
                      ),
                      Expanded(
                        child: _MetaTile(
                          icon: Icons.flag_outlined,
                          label: l10n.targetDateLabel,
                          value: p.targetDate ?? '-',
                          highlightDanger: p.isOverdue,
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 24),
                  Text(
                    l10n.leadEngineerLabel,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    p.leadEngineer?.displayName ?? '-',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14.5,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    l10n.assignedTeamLabel,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 8),
                  if (p.assignedMembers.isEmpty)
                    const Text('-')
                  else
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: p.assignedMembers
                          .map(
                            (m) => Chip(
                              avatar: CircleAvatar(
                                backgroundColor: AppColors.primaryBlue,
                                child: Text(
                                  m.displayName.isNotEmpty
                                      ? m.displayName[0].toUpperCase()
                                      : 'T',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
                                  ),
                                ),
                              ),
                              label: Text(m.displayName),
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

class _MetaTile extends StatelessWidget {
  const _MetaTile({
    required this.icon,
    required this.label,
    required this.value,
    this.highlightDanger = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final bool highlightDanger;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(
          icon,
          size: 20,
          color: highlightDanger ? AppColors.danger : AppColors.primaryBlue,
        ),
        const SizedBox(width: 8),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: Theme.of(context).textTheme.bodySmall),
            Text(
              value,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: highlightDanger ? AppColors.danger : null,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _TasksTab extends ConsumerWidget {
  const _TasksTab({required this.bundle});

  final ProjectDetailBundle bundle;

  Future<void> _showAddTaskDialog(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context)!;
    final titleCtrl = TextEditingController();
    String stage = 'INSTALLATION';
    int weight = 2;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: Text(l10n.addTaskButton),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titleCtrl,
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
                    Text('$weight',
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(l10n.cancel),
            ),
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
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
        children: [
          if (user?.canManageProjects ?? false)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: OutlinedButton.icon(
                onPressed: () => _showAddTaskDialog(context, ref),
                icon: const Icon(Icons.add_task_rounded),
                label: Text(l10n.addTaskButton),
              ),
            ),
          if (grouped.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Center(child: Text(l10n.noTasksYet)),
              ),
            )
          else
            ...grouped.entries.map(
              (entry) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      children: [
                        Container(
                          width: 4,
                          height: 18,
                          decoration: BoxDecoration(
                            color: AppColors.primaryBlue,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          L10nLabels.taskStage(l10n, entry.key),
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: AppColors.primaryBlue,
                          ),
                        ),
                      ],
                    ),
                  ),
                  ...entry.value.map((task) {
                    final canToggle = (user?.canManageProjects ?? false) ||
                        ((user?.isTechnician ?? false) &&
                            task.assignedTo.any((u) => u.id == user!.id));
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Card(
                        child: CheckboxListTile(
                          value: task.isDone,
                          activeColor: AppColors.primaryBlue,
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
                              fontWeight: FontWeight.w600,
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
                                          : AppColors.royalBlue),
                                ),
                                StatusPill(
                                  label: 'W:${task.weight}',
                                  color: AppColors.muted,
                                ),
                                SyncStatusBadge(syncStatus: task.syncStatus),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                ],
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
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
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
    final typeColor = AppColors.forUpdateType(u.updateType);
    final dt = DateTime.tryParse(u.happenedAt)?.toLocal();
    final timeLabel =
        dt != null ? DateFormat('dd MMM yyyy • HH:mm').format(dt) : u.happenedAt;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Who & When & Type
            Row(
              children: [
                CircleAvatar(
                  radius: 17,
                  backgroundColor: AppColors.primaryBlue,
                  child: Text(
                    u.authorName.isNotEmpty
                        ? u.authorName[0].toUpperCase()
                        : 'U',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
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
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        timeLabel,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                StatusPill(
                  label: L10nLabels.updateType(l10n, u.updateType),
                  color: typeColor,
                ),
              ],
            ),
            if (u.syncStatus != 'SYNCED') ...[
              const SizedBox(height: 6),
              SyncStatusBadge(syncStatus: u.syncStatus),
            ],
            if (u.locationNote.isNotEmpty || u.taskTitle != null) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  if (u.locationNote.isNotEmpty)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.place_outlined,
                            size: 15, color: AppColors.skyBlue),
                        const SizedBox(width: 3),
                        Text(u.locationNote,
                            style: Theme.of(context).textTheme.bodySmall),
                      ],
                    ),
                  if (u.taskTitle != null)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.check_box_outlined,
                            size: 15, color: AppColors.primaryBlue),
                        const SizedBox(width: 3),
                        Text(u.taskTitle!,
                            style: Theme.of(context).textTheme.bodySmall),
                      ],
                    ),
                ],
              ),
            ],
            const SizedBox(height: 10),
            Text(u.description, style: const TextStyle(fontSize: 14.5, height: 1.45)),

            // Photos Grid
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
                          borderRadius: BorderRadius.circular(12),
                          child: ph.isLocalOnly && ph.localPath != null
                              ? Image.file(
                                  File(ph.localPath!),
                                  fit: BoxFit.cover,
                                )
                              : CachedNetworkImage(
                                  imageUrl: api.resolveMediaUrl(ph.thumbnailUrl),
                                  fit: BoxFit.cover,
                                  placeholder: (_, __) => Container(
                                    color: AppColors.softBlueTint,
                                  ),
                                  errorWidget: (_, __, ___) => const Icon(
                                    Icons.broken_image_outlined,
                                  ),
                                ),
                        ),
                        Positioned(
                          left: 4,
                          bottom: 4,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.7),
                              borderRadius: BorderRadius.circular(6),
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

            const Divider(height: 20),

            // Expandable Comments & @mentions
            InkWell(
              onTap: () => setState(() => _showComments = !_showComments),
              child: Row(
                children: [
                  const Icon(Icons.comment_outlined,
                      size: 18, color: AppColors.primaryBlue),
                  const SizedBox(width: 6),
                  Text(
                    l10n.commentsCount(u.comments.length),
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppColors.primaryBlue,
                    ),
                  ),
                  const Spacer(),
                  Icon(
                    _showComments
                        ? Icons.expand_less_rounded
                        : Icons.expand_more_rounded,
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
                    color: Theme.of(context).brightness == Brightness.dark
                        ? AppColors.darkSurfaceElevated
                        : AppColors.softBlueTint,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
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
                      const SizedBox(height: 4),
                      Text(c.body, style: const TextStyle(fontSize: 13.5)),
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
                        : const Icon(Icons.send_rounded, size: 18),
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
