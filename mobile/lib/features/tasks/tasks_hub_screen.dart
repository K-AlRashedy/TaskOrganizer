import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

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
import '../projects/projects_provider.dart';
import '../updates/burst_camera_screen.dart';

class TasksHubScreen extends ConsumerStatefulWidget {
  const TasksHubScreen({super.key, this.initialType = 'ALL'});

  final String initialType; // ALL | PROJECT | SIDE

  @override
  ConsumerState<TasksHubScreen> createState() => _TasksHubScreenState();
}

class _TasksHubScreenState extends ConsumerState<TasksHubScreen> {
  // For supervisors: null = ALL team, -1 = My own tasks, >0 = specific user id
  int? _personFilter;
  late String _typeFilter; // ALL | PROJECT | SIDE
  String _statusFilter = 'OPEN'; // OPEN | DONE | ALL

  @override
  void initState() {
    super.initState();
    _typeFilter = widget.initialType;
  }

  ({int? assigneeId, bool allForSupervisor}) _queryParams(UserModel? user) {
    final isSup = user?.isSupervisor ?? false;
    if (!isSup) {
      return (assigneeId: null, allForSupervisor: false);
    }
    if (_personFilter == -1) {
      return (assigneeId: null, allForSupervisor: false);
    }
    if (_personFilter != null && _personFilter! > 0) {
      return (assigneeId: _personFilter, allForSupervisor: false);
    }
    return (assigneeId: null, allForSupervisor: true);
  }

  Future<void> _openCreateSideTaskModal(UserModel? currentUser) async {
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final l10n = AppLocalizations.of(context)!;
    final titleCtrl = TextEditingController();
    final sourceCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final happenedCtrl = TextEditingController();
    String priority = 'MEDIUM';
    final selectedAssignees = <int>{};
    List<UserModel> users = [];
    try {
      users = await ref.read(teamUsersProvider.future);
    } catch (_) {}

    if (!mounted) return;
    final created = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(
            18,
            14,
            18,
            MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Center(child: SheetHandle()),
                const SizedBox(height: 12),
                Text(
                  isAr ? 'مهمة جانبية جديدة' : 'New Side Task',
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: titleCtrl,
                  autofocus: true,
                  decoration: InputDecoration(
                    labelText: isAr ? 'عنوان المهمة *' : 'Task Title *',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: sourceCtrl,
                  decoration: InputDecoration(
                    labelText: isAr
                        ? 'مصدر التاسك (مين اللي قال عليها)'
                        : 'Task Source (Requested By)',
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: priority,
                  decoration: InputDecoration(
                    labelText: isAr ? 'الأولوية' : 'Priority',
                  ),
                  items: [
                    DropdownMenuItem(
                      value: 'LOW',
                      child: Text(isAr ? 'منخفضة' : 'Low'),
                    ),
                    DropdownMenuItem(
                      value: 'MEDIUM',
                      child: Text(isAr ? 'متوسطة' : 'Medium'),
                    ),
                    DropdownMenuItem(
                      value: 'HIGH',
                      child: Text(isAr ? 'عالية' : 'High'),
                    ),
                    DropdownMenuItem(
                      value: 'URGENT',
                      child: Text(isAr ? 'عاجلة' : 'Urgent'),
                    ),
                  ],
                  onChanged: (v) => setSheet(() => priority = v ?? 'MEDIUM'),
                ),
                if (users.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    isAr ? 'المكلف بالتنفيذ:' : 'Assign To:',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: users.map((u) {
                      final sel = selectedAssignees.contains(u.id);
                      return FilterChip(
                        label: Text(u.displayName),
                        selected: sel,
                        onSelected: (v) => setSheet(() {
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
                const SizedBox(height: 10),
                TextField(
                  controller: descCtrl,
                  maxLines: 2,
                  decoration: InputDecoration(
                    labelText: isAr ? 'المطلوب / التفاصيل' : 'Description',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: happenedCtrl,
                  maxLines: 2,
                  decoration: InputDecoration(
                    labelText: isAr
                        ? 'إيه اللي حصل / الإجراء المبدئي'
                        : 'What Happened',
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  height: 50,
                  child: FilledButton(
                    onPressed: () async {
                      if (titleCtrl.text.trim().isEmpty) return;
                      await ref.read(projectsRepositoryProvider).createSideTask(
                            title: titleCtrl.text,
                            source: sourceCtrl.text,
                            description: descCtrl.text,
                            whatHappened: happenedCtrl.text,
                            priority: priority,
                            assignedToIds: selectedAssignees.toList(),
                          );
                      if (ctx.mounted) Navigator.pop(ctx, true);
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
    titleCtrl.dispose();
    sourceCtrl.dispose();
    descCtrl.dispose();
    happenedCtrl.dispose();

    if (created == true) {
      ref.invalidate(allTasksForHubProvider(_queryParams(currentUser)));
      ref.invalidate(sideTasksProvider);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final user = ref.watch(authProvider).user;
    final isSup = user?.isSupervisor ?? false;
    final isTabletOrWider = AppBreakpoints.isTabletOrWider(context);
    final params = _queryParams(user);
    final hubAsync = ref.watch(allTasksForHubProvider(params));
    final teamUsersAsync = isSup ? ref.watch(teamUsersProvider) : null;

    return Scaffold(
      appBar: AppBar(
        title: Text(isAr ? 'المهام' : 'Tasks'),
        actions: [ConnectionStatusPill(showAvatar: !isTabletOrWider)],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openCreateSideTaskModal(user),
        icon: const Icon(Icons.add_rounded),
        label: Text(isAr ? 'مهمة جانبية' : 'Side Task'),
      ),
      body: Column(
        children: [
          // Unified Filters Bar
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
            child: Column(
              children: [
                if (isSup && teamUsersAsync != null)
                  teamUsersAsync.maybeWhen(
                    data: (users) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: DropdownButtonFormField<int?>(
                        initialValue: _personFilter,
                        isExpanded: true,
                        decoration: InputDecoration(
                          prefixIcon: const Icon(
                            Icons.people_outline_rounded,
                            size: 19,
                          ),
                          labelText: isAr ? 'عرض مهام' : 'Filter by member',
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 9,
                          ),
                        ),
                        items: [
                          DropdownMenuItem<int?>(
                            value: null,
                            child: Text(
                              isAr ? 'كل الفريق (الكل)' : 'All Team Members',
                            ),
                          ),
                          DropdownMenuItem<int?>(
                            value: -1,
                            child: Text(isAr ? 'مهامي أنا فقط' : 'My Tasks Only'),
                          ),
                          ...users.map(
                            (u) => DropdownMenuItem<int?>(
                              value: u.id,
                              child: Text(u.displayName),
                            ),
                          ),
                        ],
                        onChanged: (v) => setState(() => _personFilter = v),
                      ),
                    ),
                    orElse: () => const SizedBox.shrink(),
                  ),

                // Type filter (All / Project Tasks / Side Tasks)
                Row(
                  children: [
                    for (final item in [
                      ('ALL', isAr ? 'الكل' : 'All'),
                      ('PROJECT', isAr ? 'مهام مشاريع' : 'Projects'),
                      ('SIDE', isAr ? 'مهام جانبية' : 'Side Tasks'),
                    ])
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2.5),
                          child: ChoiceChip(
                            label: Center(
                              child: Text(
                                item.$2,
                                style: const TextStyle(fontSize: 12),
                              ),
                            ),
                            selected: _typeFilter == item.$1,
                            onSelected: (_) =>
                                setState(() => _typeFilter = item.$1),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),

                // Status filter (Open / Done / All)
                Row(
                  children: [
                    for (final item in [
                      ('OPEN', isAr ? 'المفتوحة' : 'Open'),
                      ('DONE', isAr ? 'المنجزة' : 'Done'),
                      ('ALL', isAr ? 'الكل' : 'All'),
                    ])
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2.5),
                          child: ChoiceChip(
                            label: Center(
                              child: Text(
                                item.$2,
                                style: const TextStyle(fontSize: 11.5),
                              ),
                            ),
                            selected: _statusFilter == item.$1,
                            onSelected: (_) =>
                                setState(() => _statusFilter = item.$1),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),

          Expanded(
            child: hubAsync.when(
              loading: () => const ShimmerSkeletonList(itemCount: 4),
              error: (_, __) => Center(
                child: EmptyStateView(
                  icon: Icons.error_outline_rounded,
                  title: l10n.errorGeneric,
                  accent: AppColors.danger,
                  actionLabel: l10n.retry,
                  onAction: () => ref.invalidate(allTasksForHubProvider(params)),
                ),
              ),
              data: (bundle) {
                final filteredSide = (_typeFilter == 'ALL' || _typeFilter == 'SIDE')
                    ? bundle.sideTasks.where((s) {
                        if (_statusFilter == 'OPEN') {
                          return !s.isDone && s.status != 'CANCELLED';
                        }
                        if (_statusFilter == 'DONE') return s.isDone;
                        return true;
                      }).toList()
                    : <SideTaskModel>[];

                final filteredProject =
                    (_typeFilter == 'ALL' || _typeFilter == 'PROJECT')
                        ? bundle.projectTasks.where((t) {
                            if (_statusFilter == 'OPEN') return !t.isDone;
                            if (_statusFilter == 'DONE') return t.isDone;
                            return true;
                          }).toList()
                        : <TaskModel>[];

                if (filteredSide.isEmpty && filteredProject.isEmpty) {
                  return RefreshIndicator(
                    onRefresh: () async =>
                        ref.invalidate(allTasksForHubProvider(params)),
                    child: ListView(
                      padding: const EdgeInsets.all(24),
                      children: [
                        const SizedBox(height: 40),
                        EmptyStateView(
                          icon: Icons.check_circle_outline_rounded,
                          title: isAr
                              ? 'لا توجد مهام في هذه القائمة'
                              : 'No tasks match this filter',
                        ),
                      ],
                    ),
                  );
                }

                return RefreshIndicator(
                  onRefresh: () async =>
                      ref.invalidate(allTasksForHubProvider(params)),
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 100),
                    children: [
                      if (filteredSide.isNotEmpty) ...[
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8, top: 4),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.bolt_rounded,
                                size: 17,
                                color: AppColors.warning,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                '${isAr ? "المهام الجانبية" : "Side Tasks"} (${filteredSide.length})',
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                        for (final st in filteredSide)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: _UnifiedSideTaskCard(
                              task: st,
                              isAr: isAr,
                              isDark: isDark,
                              currentUser: user,
                              onChanged: () => ref.invalidate(
                                allTasksForHubProvider(params),
                              ),
                            ),
                          ),
                      ],
                      if (filteredProject.isNotEmpty) ...[
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8, top: 6),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.folder_outlined,
                                size: 17,
                                color: AppColors.primaryBlue,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                '${isAr ? "مهام المشاريع" : "Project Tasks"} (${filteredProject.length})',
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                        for (final task in filteredProject)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: _UnifiedProjectTaskCard(
                              task: task,
                              isAr: isAr,
                              isDark: isDark,
                              canLogUpdates: user?.canLogUpdates ?? false,
                              onToggle: () async {
                                await ref
                                    .read(projectsRepositoryProvider)
                                    .toggleTaskStatus(task);
                                ref.invalidate(allTasksForHubProvider(params));
                                ref.invalidate(
                                  projectDetailProvider(task.projectId),
                                );
                              },
                            ),
                          ),
                      ],
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _UnifiedProjectTaskCard extends StatelessWidget {
  const _UnifiedProjectTaskCard({
    required this.task,
    required this.isAr,
    required this.isDark,
    required this.canLogUpdates,
    required this.onToggle,
  });

  final TaskModel task;
  final bool isAr;
  final bool isDark;
  final bool canLogUpdates;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final muted = AppColors.textSecondary(isDark);

    return AppCard(
      startAccentColor: task.isDone ? AppColors.success : AppColors.primaryBlue,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: () => context.push('/projects/${task.projectId}'),
                  child: Text(
                    '[${task.projectCode}] ${task.projectTitle}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primaryBlue,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              StatusPill(
                compact: true,
                label: L10nLabels.taskStatus(l10n, task.status),
                color: task.isDone ? AppColors.success : AppColors.warning,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            task.title,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              decoration: task.isDone ? TextDecoration.lineThrough : null,
            ),
          ),
          if (task.description.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              task.description,
              style: TextStyle(fontSize: 12.5, color: muted),
            ),
          ],
          if (task.assignedTo.isNotEmpty || task.completedBy != null) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 5,
              children: [
                for (final u in task.assignedTo)
                  StatusPill(
                    compact: true,
                    label: u.displayName,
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
              ],
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              OutlinedButton.icon(
                onPressed: onToggle,
                icon: Icon(
                  task.isDone
                      ? Icons.replay_rounded
                      : Icons.check_circle_outline_rounded,
                  size: 16,
                ),
                label: Text(
                  task.isDone
                      ? (isAr ? 'إعادة فتح' : 'Reopen')
                      : (isAr ? 'إنهاء' : 'Mark Done'),
                ),
              ),
              const Spacer(),
              if (canLogUpdates)
                FilledButton.icon(
                  onPressed: () => context.push(
                    '/updates/new?projectId=${task.projectId}&taskId=${task.id}',
                  ),
                  icon: const Icon(Icons.camera_alt_outlined, size: 16),
                  label: Text(l10n.actionLogUpdate),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _UnifiedSideTaskCard extends ConsumerStatefulWidget {
  const _UnifiedSideTaskCard({
    required this.task,
    required this.isAr,
    required this.isDark,
    required this.currentUser,
    required this.onChanged,
  });

  final SideTaskModel task;
  final bool isAr;
  final bool isDark;
  final UserModel? currentUser;
  final VoidCallback onChanged;

  @override
  ConsumerState<_UnifiedSideTaskCard> createState() =>
      _UnifiedSideTaskCardState();
}

class _UnifiedSideTaskCardState extends ConsumerState<_UnifiedSideTaskCard> {
  final _followupCtrl = TextEditingController();
  final _picker = ImagePicker();
  final List<String> _pickedPaths = [];
  bool _sending = false;
  bool _expanded = false;

  @override
  void dispose() {
    _followupCtrl.dispose();
    super.dispose();
  }

  Future<void> _setProgress(int pct) async {
    await ref.read(projectsRepositoryProvider).updateSideTask(
      widget.task.id,
      {
        'progress_percent': pct,
        if (pct >= 100) 'status': 'DONE' else if (pct > 0) 'status': 'IN_PROGRESS',
      },
    );
    widget.onChanged();
  }

  Future<void> _sendFollowup() async {
    final text = _followupCtrl.text.trim();
    if (text.isEmpty) return;
    setState(() => _sending = true);
    try {
      await ref.read(projectsRepositoryProvider).addSideTaskFollowup(
            sideTaskId: widget.task.id,
            body: text,
            photoPaths: _pickedPaths,
          );
      _followupCtrl.clear();
      _pickedPaths.clear();
      widget.onChanged();
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final st = widget.task;
    final isAr = widget.isAr;
    final isDark = widget.isDark;
    final muted = AppColors.textSecondary(isDark);
    final api = ref.watch(apiClientProvider);

    return AppCard(
      startAccentColor: st.isDone ? AppColors.success : AppColors.warning,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              StatusPill(
                compact: true,
                label: '${isAr ? "جانبية" : "Side"} · ${st.code}',
                color: AppColors.warning,
              ),
              const SizedBox(width: 6),
              StatusPill(
                compact: true,
                label: '${st.progressPercent}%',
                color: st.isDone ? AppColors.success : AppColors.primaryBlue,
              ),
              const Spacer(),
              IconButton(
                icon: Icon(
                  st.isDone
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked_rounded,
                  color: st.isDone ? AppColors.success : muted,
                ),
                onPressed: () => _setProgress(st.isDone ? 0 : 100),
              ),
              if (widget.currentUser?.canDeleteUpdates ?? false)
                IconButton(
                  icon: const Icon(
                    Icons.delete_outline_rounded,
                    size: 18,
                    color: AppColors.danger,
                  ),
                  onPressed: () async {
                    await ref
                        .read(projectsRepositoryProvider)
                        .deleteSideTask(st.id);
                    widget.onChanged();
                  },
                ),
            ],
          ),
          Text(
            st.title,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              decoration: st.isDone ? TextDecoration.lineThrough : null,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              if (st.source.isNotEmpty)
                Text(
                  '${isAr ? "المصدر" : "Source"}: ${st.source}',
                  style: TextStyle(
                    fontSize: 12,
                    color: muted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              if (st.createdBy != null)
                Text(
                  '${isAr ? "أنشأها" : "By"}: ${st.createdBy!.displayName}',
                  style: TextStyle(fontSize: 12, color: muted),
                ),
              for (final u in st.assignedTo)
                StatusPill(
                  compact: true,
                  label: u.displayName,
                  color: AppColors.primaryBlue,
                ),
              if (st.completedBy != null)
                StatusPill(
                  compact: true,
                  label: isAr
                      ? '✓ أنجزها: ${st.completedBy!.displayName}'
                      : '✓ Done by: ${st.completedBy!.displayName}',
                  color: AppColors.success,
                ),
            ],
          ),
          const SizedBox(height: 10),
          // Progress bar + 1-tap progress steps
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: st.progressPercent / 100.0,
              minHeight: 7,
              backgroundColor: AppColors.subtle(isDark),
              color: st.isDone ? AppColors.success : AppColors.warning,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              for (final step in [25, 50, 75, 100]) ...[
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        minimumSize: const Size(0, 30),
                        backgroundColor: st.progressPercent == step
                            ? (step == 100
                                ? AppColors.success.withValues(alpha: 0.15)
                                : AppColors.warning.withValues(alpha: 0.15))
                            : null,
                      ),
                      onPressed: () => _setProgress(step),
                      child: Text(
                        '$step%',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
          if (st.description.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(st.description, style: TextStyle(fontSize: 12.5, color: muted)),
          ],
          const SizedBox(height: 8),
          InkWell(
            onTap: () => setState(() => _expanded = !_expanded),
            child: Row(
              children: [
                const Icon(
                  Icons.forum_outlined,
                  size: 16,
                  color: AppColors.primaryBlue,
                ),
                const SizedBox(width: 6),
                Text(
                  '${isAr ? "التحديثات والمتابعة" : "Updates & Follow-ups"} (${st.updates.length})',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primaryBlue,
                  ),
                ),
                const Spacer(),
                Icon(
                  _expanded
                      ? Icons.expand_less_rounded
                      : Icons.expand_more_rounded,
                  size: 18,
                  color: muted,
                ),
              ],
            ),
          ),
          if (_expanded) ...[
            const SizedBox(height: 10),
            for (final u in st.updates)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.subtle(isDark),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          u.authorName,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const Spacer(),
                        if (widget.currentUser?.canEditUpdates ?? false)
                          IconButton(
                            icon: const Icon(Icons.edit_outlined, size: 16),
                            visualDensity: VisualDensity.compact,
                            onPressed: () async {
                              final c = TextEditingController(text: u.body);
                              final res = await showDialog<String>(
                                context: context,
                                builder: (ctx) => AlertDialog(
                                  title: Text(
                                    isAr ? 'تعديل التحديث' : 'Edit Update',
                                  ),
                                  content: TextField(controller: c, maxLines: 3),
                                  actions: [
                                    TextButton(
                                      onPressed: () => Navigator.pop(ctx),
                                      child: Text(isAr ? 'إلغاء' : 'Cancel'),
                                    ),
                                    FilledButton(
                                      onPressed: () =>
                                          Navigator.pop(ctx, c.text.trim()),
                                      child: Text(isAr ? 'حفظ' : 'Save'),
                                    ),
                                  ],
                                ),
                              );
                              if (res != null && res.isNotEmpty) {
                                await ref
                                    .read(projectsRepositoryProvider)
                                    .editSideTaskUpdate(u.id, res);
                                widget.onChanged();
                              }
                            },
                          ),
                        if (widget.currentUser?.canDeleteUpdates ?? false)
                          IconButton(
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              size: 16,
                              color: AppColors.danger,
                            ),
                            visualDensity: VisualDensity.compact,
                            onPressed: () async {
                              await ref
                                  .read(projectsRepositoryProvider)
                                  .deleteSideTaskUpdate(u.id);
                              widget.onChanged();
                            },
                          ),
                      ],
                    ),
                    Text(u.body, style: const TextStyle(fontSize: 13)),
                    if (u.photos.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: u.photos
                            .map(
                              (ph) => ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: CachedNetworkImage(
                                  imageUrl: api.resolveMediaUrl(ph.thumbnailUrl),
                                  width: 64,
                                  height: 64,
                                  fit: BoxFit.cover,
                                ),
                              ),
                            )
                            .toList(),
                      ),
                    ],
                  ],
                ),
              ),
            Row(
              children: [
                IconButton(
                  icon: Badge(
                    isLabelVisible: _pickedPaths.isNotEmpty,
                    label: Text('${_pickedPaths.length}'),
                    child: const Icon(Icons.camera_alt_outlined, size: 20),
                  ),
                  tooltip: isAr ? 'تصوير متتالي' : 'Burst Camera',
                  onPressed: () async {
                    final paths = await Navigator.of(context).push<List<String>>(
                      MaterialPageRoute(
                        builder: (_) => const BurstCameraScreen(),
                      ),
                    );
                    if (paths != null && paths.isNotEmpty) {
                      setState(() => _pickedPaths.addAll(paths));
                    }
                  },
                ),
                IconButton(
                  icon: const Icon(Icons.photo_library_outlined, size: 20),
                  onPressed: () async {
                    final imgs = await _picker.pickMultiImage();
                    if (imgs.isNotEmpty) {
                      setState(() {
                        _pickedPaths.addAll(imgs.map((e) => e.path));
                      });
                    }
                  },
                ),
                Expanded(
                  child: TextField(
                    controller: _followupCtrl,
                    decoration: InputDecoration(
                      hintText: isAr ? 'أضف تحديث أو متابعة...' : 'Add update...',
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                IconButton.filled(
                  onPressed: _sending ? null : _sendFollowup,
                  icon: _sending
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.send_rounded, size: 18),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
