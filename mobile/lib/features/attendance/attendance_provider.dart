import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../core/config/connection_manager.dart';
import '../../core/database/app_database.dart';
import '../../core/models/domain_models.dart';
import '../../core/network/api_client.dart';
import '../../core/sync/sync_engine.dart';
import '../auth/auth_provider.dart';

class AttendanceRepository {
  AttendanceRepository(this._ref);

  final Ref _ref;
  static const _uuid = Uuid();

  ApiClient get _api => _ref.read(apiClientProvider);
  AppDatabase get _db => _ref.read(appDatabaseProvider);
  ConnectionStatus get _conn => _ref.read(connectionManagerProvider);

  Future<List<AttendanceRecordModel>> fetchDailyRoster(String dateStr) async {
    if (_conn.isOnline) {
      try {
        final resp = await _api.dio.get<Map<String, dynamic>>(
          '/attendance/daily/',
          queryParameters: {'date': dateStr},
        );
        final rawRecords = resp.data?['records'] as List<dynamic>? ?? [];
        final records = rawRecords
            .whereType<Map<String, dynamic>>()
            .map((m) => AttendanceRecordModel.fromJson(m, syncStatus: 'SYNCED'))
            .toList();
        await _db.upsertAttendanceRecords(records);
        return records;
      } catch (_) {}
    }

    // Offline fallback: read cached attendance for date, or pre-populate from cached field technicians!
    final cached = await _db.getCachedAttendanceForDate(dateStr);
    if (cached.isNotEmpty) return cached;

    final currentUser = _ref.read(authProvider).user;
    final members = await _db.getCachedUsers(onlyFieldMembers: true);
    final filtered = (currentUser != null && currentUser.isTechnician)
        ? members.where((m) => m.id == currentUser.id).toList()
        : members;

    return filtered
        .map(
          (m) => AttendanceRecordModel(
            date: dateStr,
            technicianId: m.id,
            technician: m,
            status: 'PRESENT',
            isRecorded: false,
            syncStatus: 'SYNCED',
          ),
        )
        .toList();
  }

  /// Atomically saves the full daily roster online, or queues it in SyncQueue if offline.
  /// Returns true if saved online, false if queued offline.
  Future<bool> saveBulkRoster({
    required String dateStr,
    required List<AttendanceRecordModel> records,
  }) async {
    final batchUuid = _uuid.v4();
    final payloadRecords = records.map((r) {
      final itemUuid = r.clientUuid ?? _uuid.v4();
      return {
        'client_uuid': itemUuid,
        'technician': r.technicianId,
        'status': r.status,
        'check_in_time': r.checkInTime,
        'assigned_project': r.assignedProjectIds.isNotEmpty
            ? r.assignedProjectIds.first
            : r.assignedProjectId,
        'assigned_projects': r.assignedProjectIds,
        'assigned_task_note': r.assignedTaskNote,
        'notes': r.notes,
      };
    }).toList();

    final body = {
      'date': dateStr,
      'records': payloadRecords,
    };

    if (_conn.isOnline) {
      try {
        final resp = await _api.dio.post<Map<String, dynamic>>(
          '/attendance/bulk-upsert/',
          data: body,
        );
        if (resp.data != null && resp.data!['records'] is List) {
          final saved = (resp.data!['records'] as List<dynamic>)
              .whereType<Map<String, dynamic>>()
              .map(
                  (m) => AttendanceRecordModel.fromJson(m, syncStatus: 'SYNCED'))
              .toList();
          await _db.upsertAttendanceRecords(saved);
          return true;
        }
      } catch (_) {}
    }

    // Offline cache + SyncQueue
    final pendingRecords = records
        .map(
          (r) => r.copyWith(isRecorded: true, syncStatus: 'PENDING'),
        )
        .toList();
    await _db.upsertAttendanceRecords(pendingRecords);
    await _db.enqueueSyncItem(
      SyncQueueCompanion.insert(
        entityUuid: batchUuid,
        actionType: SyncActionTypes.bulkAttendance,
        payloadJson: jsonEncode(body),
      ),
    );
    return false;
  }

  Future<List<MonthlyTechnicianReportModel>> fetchMonthlyReport({
    required int year,
    required int month,
  }) async {
    final resp = await _api.dio.get<Map<String, dynamic>>(
      '/attendance/monthly-report/',
      queryParameters: {'year': year, 'month': month},
    );
    final raw = resp.data?['technicians'] as List<dynamic>? ?? [];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(MonthlyTechnicianReportModel.fromJson)
        .toList();
  }
}

final attendanceRepositoryProvider = Provider<AttendanceRepository>((ref) {
  return AttendanceRepository(ref);
});

final monthlyReportProvider = FutureProvider.family<
    List<MonthlyTechnicianReportModel>, ({int year, int month})>(
  (ref, params) async {
    return ref.read(attendanceRepositoryProvider).fetchMonthlyReport(
          year: params.year,
          month: params.month,
        );
  },
);
