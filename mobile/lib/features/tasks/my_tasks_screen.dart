import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/generated/app_localizations.dart';
import '../../core/l10n/l10n_helpers.dart';
import '../../core/models/domain_models.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/connection_status_pill.dart';
import '../../core/widgets/shimmer_skeleton.dart';
import '../../core/widgets/ui_kit.dart';
import '../auth/auth_provider.dart';
import '../projects/projects_provider.dart';

class MyTasksScreen extends ConsumerStatefulWidget {
  const MyTasksScreen({super.key});

  @override
  ConsumerState<MyTasksScreen> createState() => _MyTasksScreenState();
}

class _MyTasksScreenState extends ConsumerState<MyTasksScreen> {
  int? _selectedUserId;
  String _statusFilter = 'OPEN'; // OPEN | DONE | ALL

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final user = ref.watch(authProvider).user;
    final canPickUser = user?.isSupervisor ?? false;
    final tasksAsync = ref.watch(myTasksProvider(_selectedUserId));
    final teamUsersAsync = canPickUser ? ref.watch(teamUsersProvider) : null;

    return Scaffold(
      appBar: AppBar(
        title: Text(isAr ? 'المهام الخاصة' : 'My Tasks'),
        actions: const [ConnectionStatusPill(showAvatar: false)],
      ),
      body: Column(
        children: [
          // Filter bar
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Column(
              children: [
                if (canPickUser && teamUsersAsync != null)
                  teamUsersAsync.maybeWhen(
                    data: (users) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: DropdownButtonFormField<int?>(
                        initialValue: _selectedUserId,
                        isExpanded: true,
                        decoration: InputDecoration(
                          prefixIcon: const Icon(Icons.person_outline_rounded, size: 19),
                          labelText: isAr ? 'عرض مهام' : 'View tasks for',
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                        ),
                        items: [
                          DropdownMenuItem<int?>(
                            value: null,
                            child: Text(isAr ? 'مهامي أنا' : 'My own tasks'),
                          ),
                          ...users.map(
                            (u) => DropdownMenuItem<int?>(
                              value: u.id,
                              child: Text(u.displayName),
                            ),
                          ),
                        ],
                        onChanged: (v) => setState(() => _selectedUserId = v),
                      ),
                    ),
                    orElse: () => const SizedBox.shrink(),
                  ),
                Row(
                  children: [
                    for (final item in [
                      ('OPEN', isAr ? 'المفتوحة' : 'Open'),
                      ('DONE', isAr ? 'المنجزة' : 'Done'),
                      ('ALL', isAr ? 'الكل' : 'All'),
                    ]) ...[
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 3),
                          child: ChoiceChip(
                            label: Center(child: Text(item.$2)),
                            selected: _statusFilter == item.$1,
                            onSelected: (_) =>
                                setState(() => _statusFilter = item.$1),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),

          Expanded(
            child: tasksAsync.when(
              loading: () => const ShimmerSkeletonList(itemCount: 4),
              error: (_, __) => Center(
                child: EmptyStateView(
                  icon: Icons.error_outline_rounded,
                  title: l10n.errorGeneric,
                  accent: AppColors.danger,
                ),
              ),
              data: (allTasks) {
                final tasks = allTasks.where((t) {
                  if (_statusFilter == 'OPEN') return !t.isDone;
                  if (_statusFilter == 'DONE') return t.isDone;
                  return true;
                }).toList();

                if (tasks.isEmpty) {
                  return RefreshIndicator(
                    onRefresh: () async =>
                        ref.invalidate(myTasksProvider(_selectedUserId)),
                    child: ListView(
                      padding: const EdgeInsets.all(24),
                      children: [
                        const SizedBox(height: 40),
                        EmptyStateView(
                          icon: Icons.check_circle_outline_rounded,
                          title: isAr
                              ? 'لا توجد مهام مسجلة حالياً'
                              : 'No assigned tasks right now',
                        ),
                      ],
                    ),
                  );
                }

                return RefreshIndicator(
                  onRefresh: () async =>
                      ref.invalidate(myTasksProvider(_selectedUserId)),
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                    itemCount: tasks.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (context, idx) {
                      final task = tasks[idx];
                      return _MyTaskCard(
                        task: task,
                        isAr: isAr,
                        isDark: isDark,
                        canLogUpdates: user?.canLogUpdates ?? false,
                        onToggle: () async {
                          await ref
                              .read(projectsRepositoryProvider)
                              .toggleTaskStatus(task);
                          ref.invalidate(myTasksProvider(_selectedUserId));
                          ref.invalidate(projectDetailProvider(task.projectId));
                        },
                      );
                    },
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

class _MyTaskCard extends StatelessWidget {
  const _MyTaskCard({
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
      padding: const EdgeInsets.all(15),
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
          const SizedBox(height: 8),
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
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.subtle(isDark),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                task.description,
                style: TextStyle(fontSize: 12.5, color: muted, height: 1.4),
              ),
            ),
          ],
          if (task.completedBy != null) ...[
            const SizedBox(height: 8),
            StatusPill(
              compact: true,
              label: isAr
                  ? '✓ أنجزها: ${task.completedBy!.displayName}'
                  : '✓ Done by: ${task.completedBy!.displayName}',
              color: AppColors.success,
            ),
          ],
          const SizedBox(height: 12),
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
                      : (isAr ? 'إنهاء المهمة' : 'Mark Done'),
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
