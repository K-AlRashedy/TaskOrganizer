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
import '../../core/widgets/responsive_layout.dart';
import '../../core/widgets/shimmer_skeleton.dart';
import '../../core/widgets/ui_kit.dart';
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
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final filters = [
      ('ALL', l10n.filterAll, AppColors.deepNavy),
      ('IN_PROGRESS', l10n.filterInProgress, AppColors.primaryBlue),
      ('BLOCKED', l10n.filterBlocked, AppColors.warning),
      ('OVERDUE', l10n.filterOverdue, AppColors.danger),
      ('COMPLETED', l10n.filterCompleted, AppColors.success),
    ];

    final isTabletOrWider = AppBreakpoints.isTabletOrWider(context);
    final isWideToolbar = AppBreakpoints.useTwoColumnContent(context);
    final canCreate = (user?.canManageProjects ?? false) && conn.isOnline;

    final screenWidth = MediaQuery.sizeOf(context).width;
    final contentWidth = screenWidth -
        (AppBreakpoints.isWide(context) ? 248 : (isTabletOrWider ? 80 : 0));
    final gridColumns = contentWidth >= 1040 ? 3 : (contentWidth >= 620 ? 2 : 1);

    final searchField = TextField(
      controller: _searchCtrl,
      onChanged: (_) => setState(() {}),
      decoration: InputDecoration(
        hintText: l10n.searchProjectsHint,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
        prefixIcon: const Icon(Icons.search_rounded, size: 20),
        suffixIcon: _searchCtrl.text.isNotEmpty
            ? IconButton(
                icon: const Icon(Icons.close_rounded, size: 18),
                onPressed: () {
                  _searchCtrl.clear();
                  setState(() {});
                },
              )
            : null,
      ),
    );

    final filterPills = SizedBox(
      height: 36,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: filters.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, idx) {
          final (key, label, activeColor) = filters[idx];
          final selected = _selectedFilter == key;
          final pillBg = selected
              ? (key == 'ALL' && isDark ? Colors.white : activeColor)
              : AppColors.subtle(isDark);
          final pillFg = selected
              ? (key == 'ALL' && isDark ? AppColors.deepNavy : Colors.white)
              : AppColors.textSecondary(isDark);

          return Material(
            color: pillBg,
            shape: StadiumBorder(
              side: BorderSide(
                color: selected ? Colors.transparent : AppColors.border(isDark),
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => setState(() => _selectedFilter = key),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 7,
                ),
                child: Center(
                  child: Text(
                    label,
                    style: TextStyle(
                      color: pillFg,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.projectsTitle),
        actions: [
          if (canCreate && !isWideToolbar)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 6),
              child: IconButton(
                tooltip: l10n.actionNewProject,
                onPressed: _openCreateProjectSheet,
                style: IconButton.styleFrom(
                  backgroundColor: AppColors.pillPalette(
                    AppColors.primaryBlue,
                    isDark: isDark,
                  ).bg,
                  foregroundColor: AppColors.primaryBlue,
                ),
                icon: const Icon(Icons.add_rounded, size: 20),
              ),
            ),
          ConnectionStatusPill(showAvatar: !isTabletOrWider),
        ],
      ),
      body: Column(
        children: [
          // Adaptive Search Bar & Filter Strip (1 row on wide, 2 rows on phone)
          Container(
            color: AppColors.surface(isDark),
            padding: EdgeInsets.fromLTRB(
              isTabletOrWider ? 24 : 16,
              12,
              isTabletOrWider ? 24 : 16,
              12,
            ),
            child: AdaptiveContainer(
              child: isWideToolbar
                  ? Row(
                      children: [
                        SizedBox(width: 270, child: searchField),
                        const SizedBox(width: 14),
                        Expanded(child: filterPills),
                        if (canCreate) ...[
                          const SizedBox(width: 14),
                          SizedBox(
                            height: 40,
                            child: FilledButton.icon(
                              onPressed: _openCreateProjectSheet,
                              style: FilledButton.styleFrom(
                                minimumSize: const Size(0, 40),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                ),
                              ),
                              icon: const Icon(Icons.add_rounded, size: 18),
                              label: Text(
                                l10n.actionNewProject,
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                          ),
                        ],
                      ],
                    )
                  : Column(
                      children: [
                        searchField,
                        const SizedBox(height: 10),
                        filterPills,
                      ],
                    ),
            ),
          ),
          Divider(height: 1, color: AppColors.border(isDark)),

          // Adaptive Projects Bento Feed (1 col phone, 2 cols tablet, 3 cols desktop)
          Expanded(
            child: RefreshIndicator(
              color: AppColors.primaryBlue,
              onRefresh: () async {
                ref.invalidate(projectsListProvider);
                await ref.read(projectsListProvider.future);
              },
              child: projectsAsync.when(
                loading: () => const ShimmerSkeletonList(itemCount: 5),
                error: (_, __) => ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 460),
                        child: EmptyStateView(
                          icon: Icons.cloud_off_rounded,
                          title: l10n.errorGeneric,
                          accent: AppColors.danger,
                          actionLabel: l10n.retry,
                          onAction: () => ref.invalidate(projectsListProvider),
                        ),
                      ),
                    ),
                  ],
                ),
                data: (allProjects) {
                  final filtered = _applyFilters(allProjects);
                  if (filtered.isEmpty) {
                    return ListView(
                      padding: const EdgeInsets.all(20),
                      children: [
                        const SizedBox(height: 28),
                        Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 460),
                            child: EmptyStateView(
                              icon: Icons.folder_off_outlined,
                              title: l10n.noProjectsFound,
                              actionLabel:
                                  canCreate ? l10n.actionNewProject : null,
                              onAction:
                                  canCreate ? _openCreateProjectSheet : null,
                            ),
                          ),
                        ),
                      ],
                    );
                  }
                  return ListView(
                    padding: AppBreakpoints.pagePadding(
                      context,
                      bottomMobile: 96,
                      bottomWide: 36,
                    ),
                    children: [
                      AdaptiveContainer(
                        child: ResponsiveCardGrid(
                          columns: gridColumns,
                          spacing: 14,
                          children: filtered
                              .map((p) => _ProjectBentoCard(project: p))
                              .toList(),
                        ),
                      ),
                    ],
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

class _ProjectBentoCard extends StatelessWidget {
  const _ProjectBentoCard({required this.project});

  final ProjectModel project;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final priorityColor = AppColors.forPriority(project.priority);
    final statusColor = AppColors.forProjectStatus(project.status);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = AppColors.textSecondary(isDark);

    return AppCard(
      onTap: () => context.push('/projects/${project.id}'),
      startAccentColor: priorityColor,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top Code + Status & Priority Pills (flush start/end, safe wrap on narrow tablet portrait)
          SizedBox(
            width: double.infinity,
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              alignment: WrapAlignment.spaceBetween,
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
                      color: AppColors.textSecondary(isDark),
                      fontWeight: FontWeight.w800,
                      fontSize: 11.5,
                      fontFeatures: AppTheme.tabularNums,
                    ),
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    StatusPill(
                      compact: true,
                      label: L10nLabels.priority(l10n, project.priority),
                      color: priorityColor,
                    ),
                    const SizedBox(width: 6),
                    StatusPill(
                      compact: true,
                      label: L10nLabels.projectStatus(l10n, project.status),
                      color: statusColor,
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 11),

          // Project Title
          Text(
            project.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w800,
              height: 1.3,
              letterSpacing: -0.2,
              color: AppColors.textPrimary(isDark),
            ),
          ),
          const SizedBox(height: 8),

          // Location Chip + Target Date
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Icon(Icons.place_outlined, size: 14, color: muted),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        project.location,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          color: muted,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (project.targetDate != null) ...[
                const SizedBox(width: 8),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.event_outlined,
                      size: 13.5,
                      color: project.isOverdue ? AppColors.danger : muted,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      project.targetDate!,
                      style: TextStyle(
                        fontSize: 12,
                        color: project.isOverdue
                            ? (isDark
                                ? const Color(0xFFFB7185)
                                : AppColors.dangerText)
                            : muted,
                        fontWeight: project.isOverdue
                            ? FontWeight.w700
                            : FontWeight.w600,
                        fontFeatures: AppTheme.tabularNums,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),

          // Blocker Banner (if Waiting Parts / Decision)
          if (project.isBlocked && project.blockerReason.isNotEmpty) ...[
            const SizedBox(height: 11),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: isDark
                    ? AppColors.warning.withValues(alpha: 0.13)
                    : AppColors.warningBg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: AppColors.warning.withValues(alpha: 0.32),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.warning_amber_rounded,
                    size: 15,
                    color: AppColors.warning,
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      project.blockerReason,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        height: 1.35,
                        color: isDark
                            ? const Color(0xFFFBBF24)
                            : AppColors.warningText,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          // Custom Slim Progress Bar
          const SizedBox(height: 14),
          SlimProgressBar(
            percent: project.progressPercent,
            color: project.status == 'COMPLETED'
                ? AppColors.success
                : (project.isBlocked
                    ? AppColors.warning
                    : AppColors.primaryBlue),
          ),
        ],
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
        14,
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
              const SheetHandle(),
              const SizedBox(height: 16),
              Text(
                l10n.createProjectTitle,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _titleCtrl,
                decoration: InputDecoration(
                  labelText: l10n.projectTitleLabel,
                  prefixIcon: const Icon(Icons.title_rounded, size: 19),
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? l10n.fieldRequired : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _locationCtrl,
                decoration: InputDecoration(
                  labelText: l10n.projectLocationLabel,
                  prefixIcon: const Icon(Icons.place_outlined, size: 19),
                ),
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
              SizedBox(
                height: 52,
                child: FilledButton(
                  onPressed: _saving ? null : _submit,
                  child: _saving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: Colors.white,
                          ),
                        )
                      : Text(l10n.save),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
