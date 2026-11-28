import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/config/app_constants.dart';
import '../../core/config/connection_manager.dart';
import '../../core/l10n/generated/app_localizations.dart';
import '../../core/l10n/l10n_helpers.dart';
import '../../core/models/domain_models.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/connection_status_pill.dart';
import '../../core/widgets/shimmer_skeleton.dart';
import '../auth/auth_provider.dart';
import 'projects_provider.dart';

class ProjectsListScreen extends ConsumerStatefulWidget {
  const ProjectsListScreen({super.key, this.initialFilter});

  final String? initialFilter;

  @override
  ConsumerState<ProjectsListScreen> createState() => _ProjectsListScreenState();
}

class _ProjectsListScreenState extends ConsumerState<ProjectsListScreen> {
  final _searchCtrl = TextEditingController();
  late String _selectedFilter;

  @override
  void initState() {
    super.initState();
    _selectedFilter = widget.initialFilter ?? 'ALL';
  }

  @override
  void didUpdateWidget(covariant ProjectsListScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialFilter != null &&
        widget.initialFilter != oldWidget.initialFilter) {
      setState(() => _selectedFilter = widget.initialFilter!);
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<ProjectModel> _applyFilters(List<ProjectModel> all) {
    final q = _searchCtrl.text.trim().toLowerCase();
    return all.where((p) {
      final matchesFilter = switch (_selectedFilter) {
        'IN_PROGRESS' => p.status == 'IN_PROGRESS' || p.status == 'NEW',
        'BLOCKED' => p.isBlocked,
        'OVERDUE' => p.isOverdue,
        'COMPLETED' => p.status == 'COMPLETED',
        _ => true,
      };
      if (!matchesFilter) return false;
      if (q.isEmpty) return true;
      return p.code.toLowerCase().contains(q) ||
          p.title.toLowerCase().contains(q) ||
          p.location.toLowerCase().contains(q) ||
          p.blockerReason.toLowerCase().contains(q);
    }).toList();
  }

  Future<void> _openCreateProjectSheet() async {
    final created = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const _CreateProjectSheet(),
    );
    if (created == true) {
      ref.invalidate(projectsListProvider);
      ref.invalidate(dashboardSummaryProvider);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final user = ref.watch(authProvider).user;
    final conn = ref.watch(connectionManagerProvider);
    final projectsAsync = ref.watch(projectsListProvider);

    final filters = [
      ('ALL', l10n.filterAll),
      ('IN_PROGRESS', l10n.filterInProgress),
      ('BLOCKED', l10n.filterBlocked),
      ('OVERDUE', l10n.filterOverdue),
      ('COMPLETED', l10n.filterCompleted),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.projectsTitle),
        actions: [
          if ((user?.canManageProjects ?? false) && conn.isOnline)
            IconButton(
              tooltip: l10n.actionNewProject,
              onPressed: _openCreateProjectSheet,
              icon: const Icon(Icons.create_new_folder_outlined, size: 21),
            ),
          const ConnectionStatusPill(),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: l10n.searchProjectsHint,
                prefixIcon: const Icon(Icons.search_rounded, size: 20),
                suffixIcon: _searchCtrl.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear_rounded, size: 18),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() {});
                        },
                      )
                    : null,
              ),
            ),
          ),
          SizedBox(
            height: 40,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              scrollDirection: Axis.horizontal,
              itemCount: filters.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, idx) {
                final (key, label) = filters[idx];
                final selected = _selectedFilter == key;
                return FilterChip(
                  selected: selected,
                  label: Text(label),
                  showCheckmark: false,
                  selectedColor: AppColors.primaryBlue,
                  labelStyle: TextStyle(
                    color: selected ? Colors.white : null,
                    fontWeight: FontWeight.w600,
                    fontSize: 12.5,
                  ),
                  onSelected: (_) => setState(() => _selectedFilter = key),
                );
              },
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: RefreshIndicator(
              color: AppColors.primaryBlue,
              onRefresh: () async {
                ref.invalidate(projectsListProvider);
                await ref.read(projectsListProvider.future);
              },
              child: projectsAsync.when(
                loading: () => const SkeletonCardList(itemCount: 5),
                error: (e, _) => Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(l10n.errorGeneric),
                      const SizedBox(height: 8),
                      OutlinedButton(
                        onPressed: () => ref.invalidate(projectsListProvider),
                        child: Text(l10n.retry),
                      ),
                    ],
                  ),
                ),
                data: (allProjects) {
                  final filtered = _applyFilters(allProjects);
                  if (filtered.isEmpty) {
                    return ListView(
                      padding: const EdgeInsets.all(32),
                      children: [
                        const SizedBox(height: 48),
                        const Icon(
                          Icons.folder_open_outlined,
                          size: 44,
                          color: AppColors.muted,
                        ),
                        const SizedBox(height: 12),
                        Center(child: Text(l10n.noProjectsFound)),
                        if ((user?.canManageProjects ?? false) &&
                            conn.isOnline) ...[
                          const SizedBox(height: 16),
                          Center(
                            child: FilledButton.icon(
                              onPressed: _openCreateProjectSheet,
                              icon: const Icon(Icons.add_rounded, size: 18),
                              label: Text(l10n.actionNewProject),
                            ),
                          ),
                        ],
                      ],
                    );
                  }
                  return ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 92),
                    itemCount: filtered.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (context, index) =>
                        _ProjectCard(project: filtered[index]),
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

class _ProjectCard extends StatelessWidget {
  const _ProjectCard({required this.project});

  final ProjectModel project;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final priorityColor = AppColors.forPriority(project.priority);
    final statusColor = AppColors.forProjectStatus(project.status);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push('/projects/${project.id}'),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    project.code,
                    style: TextStyle(
                      color: muted,
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                      fontFeatures: AppTheme.tabularNums,
                    ),
                  ),
                  const Spacer(),
                  StatusPill(
                    label: L10nLabels.priority(l10n, project.priority),
                    color: priorityColor,
                  ),
                  const SizedBox(width: 6),
                  StatusPill(
                    label: L10nLabels.projectStatus(l10n, project.status),
                    color: statusColor,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                project.title,
                style: const TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.2,
                ),
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      project.location,
                      style: TextStyle(fontSize: 12.5, color: muted),
                    ),
                  ),
                  if (project.targetDate != null)
                    Text(
                      project.targetDate!,
                      style: TextStyle(
                        fontSize: 12,
                        color: project.isOverdue ? AppColors.dangerText : muted,
                        fontWeight: project.isOverdue
                            ? FontWeight.w700
                            : FontWeight.w500,
                        fontFeatures: AppTheme.tabularNums,
                      ),
                    ),
                ],
              ),
              if (project.isBlocked && project.blockerReason.isNotEmpty) ...[
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: isDark
                        ? AppColors.warning.withValues(alpha: 0.12)
                        : AppColors.warningBg,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: AppColors.warning.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Text(
                    project.blockerReason,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: isDark
                          ? const Color(0xFFFBBF24)
                          : AppColors.warningText,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: LinearProgressIndicator(
                        value: project.progressPercent / 100.0,
                        minHeight: 6,
                        backgroundColor:
                            isDark ? AppColors.darkBorder : AppColors.lightSubtle,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          project.status == 'COMPLETED'
                              ? AppColors.success
                              : AppColors.primaryBlue,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    '${project.progressPercent}%',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 12.5,
                      fontFeatures: AppTheme.tabularNums,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CreateProjectSheet extends ConsumerStatefulWidget {
  const _CreateProjectSheet();

  @override
  ConsumerState<_CreateProjectSheet> createState() =>
      _CreateProjectSheetState();
}

class _CreateProjectSheetState extends ConsumerState<_CreateProjectSheet> {
  final _formKey = GlobalKey<FormState>();
  final _titleCtrl = TextEditingController();
  final _locationCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _blockerCtrl = TextEditingController();

  String _category = 'PROJECT';
  String _priority = 'MEDIUM';
  String _status = 'IN_PROGRESS';
  DateTime? _targetDate;
  bool _saving = false;

  @override
  void dispose() {
    _titleCtrl.dispose();
    _locationCtrl.dispose();
    _descCtrl.dispose();
    _blockerCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now().add(const Duration(days: 7)),
      firstDate: DateTime(2024),
      lastDate: DateTime(2035),
    );
    if (picked != null) setState(() => _targetDate = picked);
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await ref.read(projectsRepositoryProvider).createProject({
        'title': _titleCtrl.text.trim(),
        'location': _locationCtrl.text.trim(),
        'description': _descCtrl.text.trim(),
        'category': _category,
        'priority': _priority,
        'status': _status,
        'blocker_reason': _blockerCtrl.text.trim(),
        if (_targetDate != null)
          'target_date': DateFormat('yyyy-MM-dd').format(_targetDate!),
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context)!.projectCreatedSuccess),
          ),
        );
        Navigator.of(context).pop(true);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context)!.errorGeneric)),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final needsBlocker =
        _status == 'WAITING_PARTS' || _status == 'WAITING_DECISION';

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        16,
        20,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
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
                l10n.createProjectTitle,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _titleCtrl,
                decoration: InputDecoration(labelText: l10n.projectTitleLabel),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? l10n.fieldRequired : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _locationCtrl,
                decoration:
                    InputDecoration(labelText: l10n.projectLocationLabel),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? l10n.fieldRequired : null,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _category,
                      decoration:
                          InputDecoration(labelText: l10n.projectCategoryLabel),
                      items: AppConstants.projectCategories
                          .map((c) => DropdownMenuItem(
                                value: c,
                                child: Text(L10nLabels.category(l10n, c)),
                              ))
                          .toList(),
                      onChanged: (v) => setState(() => _category = v!),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _priority,
                      decoration:
                          InputDecoration(labelText: l10n.projectPriorityLabel),
                      items: AppConstants.projectPriorities
                          .map((p) => DropdownMenuItem(
                                value: p,
                                child: Text(L10nLabels.priority(l10n, p)),
                              ))
                          .toList(),
                      onChanged: (v) => setState(() => _priority = v!),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _status,
                decoration: InputDecoration(labelText: l10n.projectStatusLabel),
                items: AppConstants.projectStatuses
                    .map((s) => DropdownMenuItem(
                          value: s,
                          child: Text(L10nLabels.projectStatus(l10n, s)),
                        ))
                    .toList(),
                onChanged: (v) => setState(() => _status = v!),
              ),
              if (needsBlocker) ...[
                const SizedBox(height: 12),
                TextFormField(
                  controller: _blockerCtrl,
                  decoration: InputDecoration(
                    labelText: l10n.projectBlockerReasonLabel,
                    hintText: l10n.projectBlockerHint,
                  ),
                  maxLines: 2,
                ),
              ],
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _pickDate,
                icon: const Icon(Icons.calendar_today_rounded, size: 17),
                label: Text(
                  _targetDate == null
                      ? l10n.projectTargetDateLabel
                      : '${l10n.projectTargetDateLabel}: ${DateFormat('yyyy-MM-dd').format(_targetDate!)}',
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _descCtrl,
                maxLines: 3,
                decoration:
                    InputDecoration(labelText: l10n.projectDescriptionLabel),
              ),
              const SizedBox(height: 18),
              FilledButton(
                onPressed: _saving ? null : _submit,
                child: _saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Text(l10n.save),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
