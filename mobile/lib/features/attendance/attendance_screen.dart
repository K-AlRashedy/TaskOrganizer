import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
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
import '../projects/projects_provider.dart';
import 'attendance_provider.dart';

class AttendanceScreen extends ConsumerStatefulWidget {
  const AttendanceScreen({super.key});

  @override
  ConsumerState<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends ConsumerState<AttendanceScreen> {
  DateTime _selectedDate = DateTime.now();
  DateTime _selectedMonth = DateTime(DateTime.now().year, DateTime.now().month);

  List<AttendanceRecordModel> _records = [];
  bool _loadingDaily = true;
  bool _savingRoster = false;

  String get _dateStr => DateFormat('yyyy-MM-dd').format(_selectedDate);

  @override
  void initState() {
    super.initState();
    _loadDailyRoster();
  }

  Future<void> _loadDailyRoster() async {
    setState(() => _loadingDaily = true);
    try {
      final rows = await ref
          .read(attendanceRepositoryProvider)
          .fetchDailyRoster(_dateStr);
      if (mounted) {
        setState(() {
          _records = rows;
          _loadingDaily = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingDaily = false);
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2024),
      lastDate: DateTime(2035),
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
      await _loadDailyRoster();
    }
  }

  void _shiftDay(int delta) {
    setState(
      () => _selectedDate = _selectedDate.add(Duration(days: delta)),
    );
    _loadDailyRoster();
  }

  void _shiftMonth(int delta) {
    setState(() {
      _selectedMonth =
          DateTime(_selectedMonth.year, _selectedMonth.month + delta);
    });
  }

  Future<void> _saveRoster() async {
    final l10n = AppLocalizations.of(context)!;
    setState(() => _savingRoster = true);
    try {
      final online =
          await ref.read(attendanceRepositoryProvider).saveBulkRoster(
                dateStr: _dateStr,
                records: _records,
              );
      ref.invalidate(dashboardSummaryProvider);
      ref.invalidate(
        monthlyReportProvider(
          (year: _selectedMonth.year, month: _selectedMonth.month),
        ),
      );
      await _loadDailyRoster();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              online ? l10n.rosterSavedOnline : l10n.rosterSavedOffline,
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _savingRoster = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final user = ref.watch(authProvider).user;
    final canEditRoster = user?.canManageAttendance ?? false;
    final projects = ref.watch(projectsListProvider).valueOrNull ?? const [];
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final onDutyCount = _records
        .where((r) =>
            r.status == 'PRESENT' || r.status == 'LATE' || r.status == 'ERRAND')
        .length;

    final isTabletOrWider = AppBreakpoints.isTabletOrWider(context);
    final isWideContent = AppBreakpoints.useTwoColumnContent(context);

    final saveButton = FilledButton.icon(
      onPressed: _savingRoster ? null : _saveRoster,
      icon: _savingRoster
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2.2,
                color: Colors.white,
              ),
            )
          : const Icon(Icons.check_circle_outline_rounded, size: 19),
      label: Text(l10n.saveRosterButton),
    );

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.attendanceTitle),
          actions: [ConnectionStatusPill(showAvatar: !isTabletOrWider)],
          bottom: TabBar(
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
              Tab(text: l10n.tabDailyRoster),
              Tab(text: l10n.tabMonthlyReport),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            // TAB 1: 30-Second Daily Roster
            Column(
              children: [
                // Adaptive Date Switcher & Toolbar
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    isTabletOrWider ? 24 : 16,
                    14,
                    isTabletOrWider ? 24 : 16,
                    8,
                  ),
                  child: AdaptiveContainer(
                    maxWidth: isWideContent ? 1360 : 720,
                    child: AppCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      child: isWideContent
                          ? Row(
                              children: [
                                IconButton(
                                  onPressed: () => _shiftDay(-1),
                                  icon: const Icon(Icons.chevron_left_rounded),
                                ),
                                InkWell(
                                  onTap: _pickDate,
                                  borderRadius: BorderRadius.circular(10),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 8,
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(
                                          Icons.calendar_today_rounded,
                                          size: 15,
                                          color: AppColors.primaryBlue,
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          _dateStr,
                                          style: TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 15.5,
                                            color:
                                                AppColors.textPrimary(isDark),
                                            fontFeatures: AppTheme.tabularNums,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                IconButton(
                                  onPressed: () => _shiftDay(1),
                                  icon: const Icon(Icons.chevron_right_rounded),
                                ),
                                const SizedBox(width: 10),
                                StatusPill(
                                  label: l10n.onDutySummary(
                                    onDutyCount,
                                    _records.length,
                                  ),
                                  color: AppColors.success,
                                ),
                                const Spacer(),
                                if (canEditRoster && _records.isNotEmpty)
                                  SizedBox(
                                    height: 42,
                                    child: saveButton,
                                  ),
                              ],
                            )
                          : Row(
                              children: [
                                IconButton(
                                  onPressed: () => _shiftDay(-1),
                                  icon: const Icon(Icons.chevron_left_rounded),
                                ),
                                Expanded(
                                  child: InkWell(
                                    onTap: _pickDate,
                                    borderRadius: BorderRadius.circular(12),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                          vertical: 4),
                                      child: Column(
                                        children: [
                                          Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              const Icon(
                                                Icons.calendar_today_rounded,
                                                size: 14,
                                                color: AppColors.primaryBlue,
                                              ),
                                              const SizedBox(width: 7),
                                              Text(
                                                _dateStr,
                                                style: TextStyle(
                                                  fontWeight: FontWeight.w800,
                                                  fontSize: 15.5,
                                                  color: AppColors.textPrimary(
                                                      isDark),
                                                  fontFeatures:
                                                      AppTheme.tabularNums,
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 5),
                                          StatusPill(
                                            compact: true,
                                            label: l10n.onDutySummary(
                                              onDutyCount,
                                              _records.length,
                                            ),
                                            color: AppColors.success,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                IconButton(
                                  onPressed: () => _shiftDay(1),
                                  icon: const Icon(Icons.chevron_right_rounded),
                                ),
                              ],
                            ),
                    ),
                  ),
                ),

                // Adaptive Technician Roster Feed (2 columns on wide, 1 column on narrow)
                Expanded(
                  child: _loadingDaily
                      ? const ShimmerSkeletonList(itemCount: 4)
                      : _records.isEmpty
                          ? ListView(
                              padding: const EdgeInsets.all(20),
                              children: [
                                Center(
                                  child: ConstrainedBox(
                                    constraints:
                                        const BoxConstraints(maxWidth: 460),
                                    child: EmptyStateView(
                                      icon: Icons.groups_outlined,
                                      title: l10n.noAttendanceData,
                                    ),
                                  ),
                                ),
                              ],
                            )
                          : RefreshIndicator(
                              color: AppColors.primaryBlue,
                              onRefresh: _loadDailyRoster,
                              child: ListView(
                                padding: EdgeInsets.fromLTRB(
                                  isTabletOrWider ? 24 : 16,
                                  8,
                                  isTabletOrWider ? 24 : 16,
                                  28,
                                ),
                                children: [
                                  AdaptiveContainer(
                                    maxWidth: isWideContent ? 1360 : 720,
                                    child: ResponsiveCardGrid(
                                      columns: isWideContent ? 2 : 1,
                                      spacing: 14,
                                      children: [
                                        for (var idx = 0;
                                            idx < _records.length;
                                            idx++)
                                          _TechnicianRosterCard(
                                            record: _records[idx],
                                            projects: projects,
                                            canEdit: canEditRoster,
                                            onChanged: (updated) {
                                              setState(
                                                () => _records[idx] = updated,
                                              );
                                            },
                                          ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                ),

                // Sticky Bottom Save Roster Bar (Mobile / Narrow only; Wide puts it in top toolbar)
                if (!isWideContent && canEditRoster && _records.isNotEmpty)
                  Container(
                    decoration: BoxDecoration(
                      color: AppColors.surface(isDark),
                      border: Border(
                        top: BorderSide(color: AppColors.border(isDark)),
                      ),
                    ),
                    child: SafeArea(
                      top: false,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                        child: AdaptiveContainer(
                          maxWidth: 720,
                          child: SizedBox(
                            width: double.infinity,
                            height: 52,
                            child: saveButton,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),

            // TAB 2: Monthly Technician Report
            _MonthlyReportTab(
              year: _selectedMonth.year,
              month: _selectedMonth.month,
              onPrevMonth: () => _shiftMonth(-1),
              onNextMonth: () => _shiftMonth(1),
            ),
          ],
        ),
      ),
    );
  }
}

class _TechnicianRosterCard extends StatelessWidget {
  const _TechnicianRosterCard({
    required this.record,
    required this.projects,
    required this.canEdit,
    required this.onChanged,
  });

  final AttendanceRecordModel record;
  final List<ProjectModel> projects;
  final bool canEdit;
  final ValueChanged<AttendanceRecordModel> onChanged;

  Future<void> _pickProjectSheet(BuildContext context) async {
    final l10n = AppLocalizations.of(context)!;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final selectedIds = Set<int>.from(record.assignedProjectIds);

    final confirmed = await showModalBottomSheet<Set<int>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.62,
          minChildSize: 0.4,
          maxChildSize: 0.88,
          builder: (ctx, scrollCtrl) => Column(
            children: [
              const SizedBox(height: 12),
              const SheetHandle(),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 16, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        l10n.assignedProjectLabel,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    if (selectedIds.isNotEmpty)
                      TextButton(
                        onPressed: () => setSheetState(selectedIds.clear),
                        child: Text(l10n.unassignedProject),
                      ),
                    FilledButton(
                      onPressed: () => Navigator.of(ctx).pop(selectedIds),
                      child: Text(l10n.save),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: AppColors.border(isDark)),
              Expanded(
                child: ListView(
                  controller: scrollCtrl,
                  padding: const EdgeInsets.all(14),
                  children: [
                    ...projects.map(
                      (p) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: _ProjectPickRow(
                          code: p.code,
                          title: p.title,
                          subtitle: p.location,
                          selected: selectedIds.contains(p.id),
                          onTap: () => setSheetState(() {
                            if (selectedIds.contains(p.id)) {
                              selectedIds.remove(p.id);
                            } else {
                              selectedIds.add(p.id);
                            }
                          }),
                        ),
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

    if (confirmed == null) return;
    if (confirmed.isEmpty) {
      onChanged(record.copyWith(clearAssignedProject: true));
    } else {
      final chosenList =
          projects.where((p) => confirmed.contains(p.id)).toList();
      final first = chosenList.isNotEmpty ? chosenList.first : null;
      onChanged(
        record.copyWith(
          assignedProjectId: first?.id,
          assignedProjectCode: first?.code,
          assignedProjectTitle: first?.title,
          assignedProjectIds: chosenList.map((p) => p.id).toList(),
          assignedProjectsDetail: chosenList
              .map((p) => {'id': p.id, 'code': p.code, 'title': p.title})
              .toList(),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final statusColor = AppColors.forAttendanceStatus(record.status);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = AppColors.textSecondary(isDark);
    final isAr = Localizations.localeOf(context).languageCode == 'ar';

    String assignedLabel;
    if (record.assignedProjectsDetail.isNotEmpty) {
      assignedLabel = record.assignedProjectsDetail
          .map((p) => '[${p['code'] ?? ''}] ${p['title'] ?? ''}')
          .join(' • ');
    } else if (record.assignedProjectIds.isNotEmpty) {
      final matched =
          projects.where((p) => record.assignedProjectIds.contains(p.id));
      assignedLabel = matched.isNotEmpty
          ? matched.map((p) => '[${p.code}] ${p.title}').join(' • ')
          : '[${record.assignedProjectCode ?? ''}] ${record.assignedProjectTitle ?? ''}';
    } else if (record.assignedProjectId != null) {
      assignedLabel =
          '[${record.assignedProjectCode ?? ''}] ${record.assignedProjectTitle ?? ''}';
    } else {
      assignedLabel = l10n.unassignedProject;
    }

    return AppCard(
      startAccentColor: statusColor,
      padding: const EdgeInsets.all(15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header: Avatar + Name + Job Title + Recorded/Sync Badge
          Row(
            children: [
              AvatarCircle(
                name: record.technician.displayName,
                size: 38,
                accent: statusColor,
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      record.technician.displayName,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                      ),
                    ),
                    if (record.technician.jobTitle.isNotEmpty)
                      Text(
                        record.technician.jobTitle,
                        style: TextStyle(fontSize: 12.5, color: muted),
                      ),
                    if (record.technician.isSupervisor)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: StatusPill(
                          compact: true,
                          label: isAr
                              ? 'كل المشاريع (متابعة عامة)'
                              : 'All Projects (Supervisor)',
                          color: AppColors.primaryBlue,
                        ),
                      ),
                  ],
                ),
              ),
              if (!record.isRecorded)
                StatusPill(
                  compact: true,
                  label: l10n.notRecordedYet,
                  color: AppColors.muted,
                )
              else
                SyncStatusBadge(syncStatus: record.syncStatus),
            ],
          ),
          const SizedBox(height: 13),

          // Clean 3-Option Segmented Status Row (حاضر / غائب / أجازة)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
              color: AppColors.canvas(isDark),
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: AppColors.border(isDark)),
            ),
            child: Row(
              children: [
                for (var idx = 0;
                    idx < AppConstants.attendanceStatuses.length;
                    idx++) ...[
                  if (idx > 0) const SizedBox(width: 5),
                  Expanded(
                    child: Builder(
                      builder: (context) {
                        final st = AppConstants.attendanceStatuses[idx];
                        final selected = record.status == st;
                        final col = AppColors.forAttendanceStatus(st);
                        return Material(
                          color: selected ? col : Colors.transparent,
                          borderRadius: BorderRadius.circular(9),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: canEdit
                                ? () {
                                    final nowTime = DateFormat('HH:mm:ss')
                                        .format(DateTime.now());
                                    final absentish =
                                        st == 'ABSENT' || st == 'LEAVE';
                                    onChanged(
                                      record.copyWith(
                                        status: st,
                                        checkInTime: absentish
                                            ? null
                                            : (record.checkInTime ?? nowTime),
                                        clearCheckInTime: absentish,
                                        clearAssignedProject: absentish,
                                      ),
                                    );
                                  }
                                : null,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 9,
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Container(
                                    width: 6,
                                    height: 6,
                                    decoration: BoxDecoration(
                                      color: selected ? Colors.white : col,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 5),
                                  Flexible(
                                    child: Text(
                                      L10nLabels.attendanceStatus(l10n, st),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        color: selected
                                            ? Colors.white
                                            : AppColors.textSecondary(isDark),
                                      ),
                                    ),
                                  ),
                                ],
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
          const SizedBox(height: 11),

          // Assigned Project Pill Selector (opens ModalBottomSheet)
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: canEdit ? () => _pickProjectSheet(context) : null,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.subtle(isDark),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border(isDark)),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.folder_outlined,
                    size: 16,
                    color: record.assignedProjectId != null
                        ? AppColors.primaryBlue
                        : muted,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      assignedLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: record.assignedProjectId != null
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: record.assignedProjectId != null
                            ? AppColors.textPrimary(isDark)
                            : muted,
                      ),
                    ),
                  ),
                  if (canEdit)
                    Icon(
                      Icons.unfold_more_rounded,
                      size: 18,
                      color: muted,
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),

          // Compact Task Note Input
          TextFormField(
            key: ValueKey('note-${record.date}-${record.technicianId}'),
            initialValue: record.assignedTaskNote,
            enabled: canEdit,
            style: const TextStyle(fontSize: 13),
            decoration: InputDecoration(
              hintText: l10n.taskNoteHint,
              isDense: true,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              prefixIcon: const Icon(Icons.notes_rounded, size: 17),
            ),
            onChanged: (v) => onChanged(record.copyWith(assignedTaskNote: v)),
          ),
        ],
      ),
    );
  }
}

class _ProjectPickRow extends StatelessWidget {
  const _ProjectPickRow({
    required this.title,
    required this.selected,
    required this.onTap,
    this.code,
    this.subtitle,
  });

  final String? code;
  final String title;
  final String? subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      borderColor: selected ? AppColors.primaryBlue : AppColors.border(isDark),
      backgroundColor: selected
          ? AppColors.pillPalette(AppColors.primaryBlue, isDark: isDark).bg
          : AppColors.surface(isDark),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (code != null)
                  Text(
                    code!,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primaryBlue,
                      fontFeatures: AppTheme.tabularNums,
                    ),
                  ),
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (subtitle != null && subtitle!.isNotEmpty)
                  Text(
                    subtitle!,
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary(isDark),
                    ),
                  ),
              ],
            ),
          ),
          if (selected)
            const Icon(
              Icons.check_circle_rounded,
              color: AppColors.primaryBlue,
              size: 20,
            ),
        ],
      ),
    );
  }
}

class _MonthlyReportTab extends ConsumerWidget {
  const _MonthlyReportTab({
    required this.year,
    required this.month,
    required this.onPrevMonth,
    required this.onNextMonth,
  });

  final int year;
  final int month;
  final VoidCallback onPrevMonth;
  final VoidCallback onNextMonth;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final conn = ref.watch(connectionManagerProvider);
    final monthLabel = DateFormat('MMMM yyyy').format(DateTime(year, month));
    final reportAsync =
        ref.watch(monthlyReportProvider((year: year, month: month)));

    final isTabletOrWider = AppBreakpoints.isTabletOrWider(context);
    final isWideContent = AppBreakpoints.useTwoColumnContent(context);

    return Column(
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(
            isTabletOrWider ? 24 : 16,
            14,
            isTabletOrWider ? 24 : 16,
            8,
          ),
          child: AdaptiveContainer(
            maxWidth: isWideContent ? 1360 : 720,
            child: AppCard(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: Row(
                children: [
                  IconButton(
                    onPressed: onPrevMonth,
                    icon: const Icon(Icons.chevron_left_rounded),
                  ),
                  Expanded(
                    child: Text(
                      monthLabel,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15.5,
                        fontFeatures: AppTheme.tabularNums,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: onNextMonth,
                    icon: const Icon(Icons.chevron_right_rounded),
                  ),
                ],
              ),
            ),
          ),
        ),
        Expanded(
          child: !conn.isOnline
              ? Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 460),
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: EmptyStateView(
                        icon: Icons.cloud_off_rounded,
                        title: l10n.reportsOfflineNotice,
                        accent: AppColors.warning,
                      ),
                    ),
                  ),
                )
              : reportAsync.when(
                  loading: () => const ShimmerSkeletonList(itemCount: 4),
                  error: (_, __) => Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 460),
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: EmptyStateView(
                          icon: Icons.error_outline_rounded,
                          title: l10n.errorGeneric,
                          accent: AppColors.danger,
                          actionLabel: l10n.retry,
                          onAction: () => ref.invalidate(
                            monthlyReportProvider((year: year, month: month)),
                          ),
                        ),
                      ),
                    ),
                  ),
                  data: (rows) {
                    if (rows.isEmpty) {
                      return Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 460),
                          child: Padding(
                            padding: const EdgeInsets.all(20),
                            child: EmptyStateView(
                              icon: Icons.bar_chart_rounded,
                              title: l10n.noAttendanceData,
                            ),
                          ),
                        ),
                      );
                    }
                    return ListView(
                      padding: EdgeInsets.fromLTRB(
                        isTabletOrWider ? 24 : 16,
                        8,
                        isTabletOrWider ? 24 : 16,
                        28,
                      ),
                      children: [
                        AdaptiveContainer(
                          maxWidth: isWideContent ? 1360 : 720,
                          child: ResponsiveCardGrid(
                            columns: isWideContent ? 2 : 1,
                            spacing: 14,
                            children: rows.map((r) {
                              final totalDays = r.present +
                                  r.late +
                                  r.absent +
                                  r.leave +
                                  r.errand +
                                  r.dayOff;
                              final activeDays = r.present + r.late + r.errand;
                              final pct = totalDays > 0
                                  ? ((activeDays / totalDays) * 100).round()
                                  : 0;

                              return AppCard(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        AvatarCircle(
                                          name: r.technician.displayName,
                                          size: 36,
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Text(
                                            r.technician.displayName,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w800,
                                              fontSize: 15,
                                            ),
                                          ),
                                        ),
                                        StatusPill(
                                          compact: true,
                                          label:
                                              '${r.distinctProjectsCount} ${l10n.monthlyProjectsWorked}',
                                          color: AppColors.primaryBlue,
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 12),
                                    SlimProgressBar(
                                      percent: pct,
                                      color: AppColors.success,
                                    ),
                                    const SizedBox(height: 12),
                                    Wrap(
                                      spacing: 7,
                                      runSpacing: 7,
                                      children: [
                                        StatusPill(
                                          compact: true,
                                          label:
                                              '${l10n.attPresent}: ${r.present}',
                                          color: AppColors.success,
                                        ),
                                        StatusPill(
                                          compact: true,
                                          label: '${l10n.attLate}: ${r.late}',
                                          color: AppColors.warning,
                                        ),
                                        StatusPill(
                                          compact: true,
                                          label:
                                              '${l10n.attAbsent}: ${r.absent}',
                                          color: AppColors.danger,
                                        ),
                                        StatusPill(
                                          compact: true,
                                          label: '${l10n.attLeave}: ${r.leave}',
                                          color: AppColors.indigo,
                                        ),
                                        StatusPill(
                                          compact: true,
                                          label:
                                              '${l10n.attErrand}: ${r.errand}',
                                          color: AppColors.info,
                                        ),
                                        StatusPill(
                                          compact: true,
                                          label:
                                              '${l10n.monthlyUpdatesLogged}: ${r.updatesLogged}',
                                          color: AppColors.muted,
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      ],
                    );
                  },
                ),
        ),
      ],
    );
  }
}
