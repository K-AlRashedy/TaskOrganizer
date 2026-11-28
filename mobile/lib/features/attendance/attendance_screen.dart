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
import '../../core/widgets/shimmer_skeleton.dart';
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
      _selectedMonth = DateTime(_selectedMonth.year, _selectedMonth.month + delta);
    });
  }

  Future<void> _saveRoster() async {
    final l10n = AppLocalizations.of(context)!;
    setState(() => _savingRoster = true);
    try {
      final online = await ref.read(attendanceRepositoryProvider).saveBulkRoster(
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

    final onDutyCount = _records
        .where((r) =>
            r.status == 'PRESENT' || r.status == 'LATE' || r.status == 'ERRAND')
        .length;

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.attendanceTitle),
          actions: const [ConnectionStatusPill()],
          bottom: TabBar(
            labelColor: AppColors.primaryBlue,
            indicatorColor: AppColors.primaryBlue,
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
                // Date Picker Header Bar
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  color: Theme.of(context).brightness == Brightness.dark
                      ? AppColors.darkSurface
                      : AppColors.softBlueTint,
                  child: Row(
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
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Column(
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Icon(
                                      Icons.calendar_today_rounded,
                                      size: 16,
                                      color: AppColors.primaryBlue,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      _dateStr,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 16,
                                        color: AppColors.primaryBlue,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  l10n.onDutySummary(
                                    onDutyCount,
                                    _records.length,
                                  ),
                                  style: Theme.of(context).textTheme.bodySmall,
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

                // Technician Cards
                Expanded(
                  child: _loadingDaily
                      ? const SkeletonCardList(itemCount: 4)
                      : _records.isEmpty
                          ? Center(child: Text(l10n.noAttendanceData))
                          : RefreshIndicator(
                              onRefresh: _loadDailyRoster,
                              child: ListView.separated(
                                padding:
                                    const EdgeInsets.fromLTRB(16, 12, 16, 20),
                                itemCount: _records.length,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(height: 12),
                                itemBuilder: (context, idx) {
                                  final rec = _records[idx];
                                  return _TechnicianRosterCard(
                                    record: rec,
                                    projects: projects,
                                    canEdit: canEditRoster,
                                    onChanged: (updated) {
                                      setState(() => _records[idx] = updated);
                                    },
                                  );
                                },
                              ),
                            ),
                ),

                // Sticky Single Save Roster Button (Engineer / Admin)
                if (canEditRoster && _records.isNotEmpty)
                  SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                      child: SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: _savingRoster ? null : _saveRoster,
                          icon: _savingRoster
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.save_rounded),
                          label: Text(l10n.saveRosterButton),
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

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final statusColor = AppColors.forAttendanceStatus(record.status);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: statusColor.withValues(alpha: 0.16),
                  child: Text(
                    record.technician.displayName.isNotEmpty
                        ? record.technician.displayName[0].toUpperCase()
                        : 'T',
                    style: TextStyle(
                      color: statusColor,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        record.technician.displayName,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                      if (record.technician.jobTitle.isNotEmpty)
                        Text(
                          record.technician.jobTitle,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                    ],
                  ),
                ),
                if (!record.isRecorded)
                  StatusPill(
                    label: l10n.notRecordedYet,
                    color: AppColors.muted,
                  )
                else
                  SyncStatusBadge(syncStatus: record.syncStatus),
              ],
            ),
            const SizedBox(height: 12),

            // 30-Second 1-Tap Status Chip Grid
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: AppConstants.attendanceStatuses.map((st) {
                final selected = record.status == st;
                final col = AppColors.forAttendanceStatus(st);
                return ChoiceChip(
                  selected: selected,
                  showCheckmark: false,
                  selectedColor: col,
                  label: Text(L10nLabels.attendanceStatus(l10n, st)),
                  labelStyle: TextStyle(
                    color: selected ? Colors.white : null,
                    fontWeight: FontWeight.w700,
                    fontSize: 12.5,
                  ),
                  onSelected: canEdit
                      ? (_) {
                          final nowTime = DateFormat('HH:mm:ss')
                              .format(DateTime.now());
                          final absentish =
                              st == 'ABSENT' || st == 'LEAVE' || st == 'DAY_OFF';
                          onChanged(
                            record.copyWith(
                              status: st,
                              checkInTime: absentish
                                  ? null
                                  : (record.checkInTime ?? nowTime),
                              clearCheckInTime: absentish,
                            ),
                          );
                        }
                      : null,
                );
              }).toList(),
            ),
            const SizedBox(height: 12),

            // Assigned Project Dropdown
            DropdownButtonFormField<int?>(
              initialValue: projects.any((p) => p.id == record.assignedProjectId)
                  ? record.assignedProjectId
                  : null,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: l10n.assignedProjectLabel,
                isDense: true,
                prefixIcon: const Icon(Icons.work_outline_rounded, size: 19),
              ),
              items: [
                DropdownMenuItem<int?>(
                  value: null,
                  child: Text(l10n.unassignedProject),
                ),
                ...projects.map((p) => DropdownMenuItem<int?>(
                      value: p.id,
                      child: Text(
                        '[${p.code}] ${p.title}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    )),
              ],
              onChanged: canEdit
                  ? (pid) {
                      if (pid == null) {
                        onChanged(record.copyWith(clearAssignedProject: true));
                      } else {
                        final proj =
                            projects.where((p) => p.id == pid).firstOrNull;
                        onChanged(
                          record.copyWith(
                            assignedProjectId: pid,
                            assignedProjectCode: proj?.code,
                            assignedProjectTitle: proj?.title,
                          ),
                        );
                      }
                    }
                  : null,
            ),
            const SizedBox(height: 10),

            // Assigned Task Note
            TextFormField(
              key: ValueKey('note-${record.date}-${record.technicianId}'),
              initialValue: record.assignedTaskNote,
              enabled: canEdit,
              decoration: InputDecoration(
                hintText: l10n.taskNoteHint,
                isDense: true,
                prefixIcon: const Icon(Icons.notes_rounded, size: 19),
              ),
              onChanged: (v) => onChanged(record.copyWith(assignedTaskNote: v)),
            ),
          ],
        ),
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

    return Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          color: Theme.of(context).brightness == Brightness.dark
              ? AppColors.darkSurface
              : AppColors.softBlueTint,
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
                    fontSize: 16,
                    color: AppColors.primaryBlue,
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
        Expanded(
          child: !conn.isOnline
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      l10n.reportsOfflineNotice,
                      textAlign: TextAlign.center,
                    ),
                  ),
                )
              : reportAsync.when(
                  loading: () => const SkeletonCardList(itemCount: 4),
                  error: (_, __) => Center(
                    child: OutlinedButton(
                      onPressed: () => ref.invalidate(
                        monthlyReportProvider((year: year, month: month)),
                      ),
                      child: Text(l10n.retry),
                    ),
                  ),
                  data: (rows) {
                    if (rows.isEmpty) {
                      return Center(child: Text(l10n.noAttendanceData));
                    }
                    return ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: rows.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 12),
                      itemBuilder: (context, idx) {
                        final r = rows[idx];
                        return Card(
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        r.technician.displayName,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 15.5,
                                        ),
                                      ),
                                    ),
                                    StatusPill(
                                      label:
                                          '${r.distinctProjectsCount} ${l10n.monthlyProjectsWorked}',
                                      color: AppColors.primaryBlue,
                                    ),
                                    const SizedBox(width: 6),
                                    StatusPill(
                                      label:
                                          '${r.updatesLogged} ${l10n.monthlyUpdatesLogged}',
                                      color: AppColors.skyBlue,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    _CountChip(l10n.attPresent, r.present,
                                        AppColors.success),
                                    _CountChip(
                                        l10n.attLate, r.late, AppColors.warning),
                                    _CountChip(l10n.attAbsent, r.absent,
                                        AppColors.danger),
                                    _CountChip(l10n.attLeave, r.leave,
                                        AppColors.indigo),
                                    _CountChip(l10n.attErrand, r.errand,
                                        AppColors.skyBlue),
                                    _CountChip(l10n.attDayOff, r.dayOff,
                                        AppColors.muted),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _CountChip extends StatelessWidget {
  const _CountChip(this.label, this.count, this.color);

  final String label;
  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Text(
        '$label: $count',
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w700,
          fontSize: 12.5,
        ),
      ),
    );
  }
}
