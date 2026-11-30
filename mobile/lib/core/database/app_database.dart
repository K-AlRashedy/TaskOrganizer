import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/domain_models.dart';

part 'app_database.g.dart';

class CachedUsers extends Table {
  IntColumn get id => integer()();
  TextColumn get username => text()();
  TextColumn get displayName => text()();
  TextColumn get role => text()();
  BoolColumn get isActiveFieldMember =>
      boolean().withDefault(const Constant(true))();
  TextColumn get jsonPayload => text()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class CachedProjects extends Table {
  IntColumn get id => integer()();
  TextColumn get code => text()();
  TextColumn get title => text()();
  TextColumn get location => text()();
  TextColumn get status => text()();
  TextColumn get priority => text()();
  IntColumn get progressPercent => integer().withDefault(const Constant(0))();
  BoolColumn get isOverdue => boolean().withDefault(const Constant(false))();
  TextColumn get updatedAt => text().withDefault(const Constant(''))();
  TextColumn get jsonPayload => text()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class CachedTasks extends Table {
  TextColumn get localKey => text()(); // 'id:<serverId>' or 'uuid:<clientUuid>'
  IntColumn get serverId => integer().nullable()();
  TextColumn get clientUuid => text().nullable()();
  IntColumn get projectId => integer()();
  TextColumn get stage => text()();
  TextColumn get status => text()();
  IntColumn get orderIndex => integer().withDefault(const Constant(0))();
  TextColumn get syncStatus => text().withDefault(const Constant('SYNCED'))();
  TextColumn get jsonPayload => text()();

  @override
  Set<Column<Object>> get primaryKey => {localKey};
}

class CachedUpdates extends Table {
  TextColumn get localKey => text()(); // 'id:<serverId>' or 'uuid:<clientUuid>'
  IntColumn get serverId => integer().nullable()();
  TextColumn get clientUuid => text().nullable()();
  IntColumn get projectId => integer()();
  TextColumn get happenedAt => text()();
  TextColumn get syncStatus => text().withDefault(const Constant('SYNCED'))();
  TextColumn get jsonPayload => text()();

  @override
  Set<Column<Object>> get primaryKey => {localKey};
}

class CachedComments extends Table {
  TextColumn get localKey => text()();
  IntColumn get serverId => integer().nullable()();
  TextColumn get clientUuid => text().nullable()();
  IntColumn get updateId => integer().nullable()();
  TextColumn get updateClientUuid => text().nullable()();
  TextColumn get createdAt => text()();
  TextColumn get syncStatus => text().withDefault(const Constant('SYNCED'))();
  TextColumn get jsonPayload => text()();

  @override
  Set<Column<Object>> get primaryKey => {localKey};
}

class CachedAttendance extends Table {
  TextColumn get localKey => text()(); // '<date>:<technicianId>'
  TextColumn get dateStr => text()();
  IntColumn get technicianId => integer()();
  TextColumn get status => text()();
  TextColumn get syncStatus => text().withDefault(const Constant('SYNCED'))();
  TextColumn get jsonPayload => text()();

  @override
  Set<Column<Object>> get primaryKey => {localKey};
}

/// Ordered Write Outbox supporting parent-child UUID resolution & exponential backoff.
class SyncQueue extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get entityUuid => text()();
  TextColumn get actionType => text()();
  // CREATE_TASK, UPDATE_TASK_STATUS, CREATE_UPDATE, UPLOAD_PHOTO, CREATE_COMMENT, BULK_ATTENDANCE
  TextColumn get parentEntityUuid => text().nullable()();
  IntColumn get resolvedParentId => integer().nullable()();
  TextColumn get payloadJson => text()();
  TextColumn get localFilePath => text().nullable()();
  TextColumn get status => text().withDefault(const Constant('PENDING'))();
  // PENDING, SYNCING, FAILED
  IntColumn get retryCount => integer().withDefault(const Constant(0))();
  TextColumn get lastError => text().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get nextRetryAt => dateTime().nullable()();
}

@DriftDatabase(
  tables: [
    CachedUsers,
    CachedProjects,
    CachedTasks,
    CachedUpdates,
    CachedComments,
    CachedAttendance,
    SyncQueue,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor])
      : super(executor ?? driftDatabase(name: 'industrial_proj_mgmt_db'));

  @override
  int get schemaVersion => 1;

  // --- Users ---
  Future<void> upsertUsers(List<UserModel> users) async {
    await batch((b) {
      b.insertAllOnConflictUpdate(
        cachedUsers,
        users
            .map(
              (u) => CachedUsersCompanion.insert(
                id: Value(u.id),
                username: u.username,
                displayName: u.displayName,
                role: u.role,
                isActiveFieldMember: Value(u.isActiveFieldMember),
                jsonPayload: jsonEncode(u.toJson()),
              ),
            )
            .toList(),
      );
    });
  }

  Future<List<UserModel>> getCachedUsers({bool onlyFieldMembers = false}) async {
    final query = select(cachedUsers);
    if (onlyFieldMembers) {
      query.where((t) => t.isActiveFieldMember.equals(true));
    }
    final rows = await query.get();
    return rows
        .map((r) => UserModel.fromJson(jsonDecode(r.jsonPayload) as Map<String, dynamic>))
        .toList();
  }

  // --- Projects ---
  Future<void> upsertProjects(List<ProjectModel> projects) async {
    await batch((b) {
      b.insertAllOnConflictUpdate(
        cachedProjects,
        projects
            .map(
              (p) => CachedProjectsCompanion.insert(
                id: Value(p.id),
                code: p.code,
                title: p.title,
                location: p.location,
                status: p.status,
                priority: p.priority,
                progressPercent: Value(p.progressPercent),
                isOverdue: Value(p.isOverdue),
                updatedAt: Value(p.updatedAt ?? ''),
                jsonPayload: jsonEncode(p.toJson()),
              ),
            )
            .toList(),
      );
    });
  }

  Future<List<ProjectModel>> getCachedProjects() async {
    final rows = await (select(cachedProjects)
          ..orderBy([(t) => OrderingTerm.desc(t.updatedAt)]))
        .get();
    return rows
        .map((r) => ProjectModel.fromJson(jsonDecode(r.jsonPayload) as Map<String, dynamic>))
        .toList();
  }

  Future<ProjectModel?> getCachedProject(int id) async {
    final row = await (select(cachedProjects)..where((t) => t.id.equals(id)))
        .getSingleOrNull();
    if (row == null) return null;
    return ProjectModel.fromJson(jsonDecode(row.jsonPayload) as Map<String, dynamic>);
  }

  // --- Tasks ---
  Future<void> replaceServerTasksForProject(
    int projectId,
    List<TaskModel> tasks,
  ) async {
    await transaction(() async {
      // Preserve locally pending tasks while replacing synced server rows
      await (delete(cachedTasks)
            ..where(
              (t) => t.projectId.equals(projectId) & t.syncStatus.equals('SYNCED'),
            ))
          .go();
      for (final task in tasks) {
        final key = task.clientUuid != null && task.clientUuid!.isNotEmpty
            ? 'uuid:${task.clientUuid}'
            : 'id:${task.id}';
        await into(cachedTasks).insertOnConflictUpdate(
          CachedTasksCompanion.insert(
            localKey: key,
            serverId: Value(task.id),
            clientUuid: Value(task.clientUuid),
            projectId: task.projectId,
            stage: task.stage,
            status: task.status,
            orderIndex: Value(task.order),
            syncStatus: const Value('SYNCED'),
            jsonPayload: jsonEncode(task.toJson()),
          ),
        );
      }
    });
  }

  Future<void> upsertTask(TaskModel task) async {
    final key = task.clientUuid != null && task.clientUuid!.isNotEmpty
        ? 'uuid:${task.clientUuid}'
        : 'id:${task.id}';
    await into(cachedTasks).insertOnConflictUpdate(
      CachedTasksCompanion.insert(
        localKey: key,
        serverId: Value(task.id > 0 ? task.id : null),
        clientUuid: Value(task.clientUuid),
        projectId: task.projectId,
        stage: task.stage,
        status: task.status,
        orderIndex: Value(task.order),
        syncStatus: Value(task.syncStatus),
        jsonPayload: jsonEncode(task.toJson()),
      ),
    );
  }

  Future<List<TaskModel>> getCachedTasksForProject(int projectId) async {
    final rows = await (select(cachedTasks)
          ..where((t) => t.projectId.equals(projectId))
          ..orderBy([(t) => OrderingTerm.asc(t.orderIndex)]))
        .get();
    return rows
        .map(
          (r) => TaskModel.fromJson(
            jsonDecode(r.jsonPayload) as Map<String, dynamic>,
            syncStatus: r.syncStatus,
          ),
        )
        .toList();
  }

  // --- Updates ---
  Future<void> replaceServerUpdatesForProject(
    int projectId,
    List<ProjectUpdateModel> updates,
  ) async {
    await transaction(() async {
      await (delete(cachedUpdates)
            ..where(
              (u) => u.projectId.equals(projectId) & u.syncStatus.equals('SYNCED'),
            ))
          .go();
      await upsertUpdates(updates);
    });
  }

  Future<void> deleteCachedUpdateByServerId(int serverId) async {
    await (delete(cachedUpdates)
          ..where((u) => u.serverId.equals(serverId)))
        .go();
  }

  Future<void> upsertUpdates(List<ProjectUpdateModel> updates) async {
    for (final u in updates) {
      final key = u.clientUuid != null && u.clientUuid!.isNotEmpty
          ? 'uuid:${u.clientUuid}'
          : 'id:${u.id}';
      await into(cachedUpdates).insertOnConflictUpdate(
        CachedUpdatesCompanion.insert(
          localKey: key,
          serverId: Value(u.id > 0 ? u.id : null),
          clientUuid: Value(u.clientUuid),
          projectId: u.projectId,
          happenedAt: u.happenedAt,
          syncStatus: Value(u.syncStatus),
          jsonPayload: jsonEncode(u.toJson()),
        ),
      );
    }
  }

  Future<List<ProjectUpdateModel>> getCachedUpdates({
    int? projectId,
    int limit = 50,
  }) async {
    final query = select(cachedUpdates)
      ..orderBy([(t) => OrderingTerm.desc(t.happenedAt)])
      ..limit(limit);
    if (projectId != null) {
      query.where((t) => t.projectId.equals(projectId));
    }
    final rows = await query.get();
    return rows
        .map(
          (r) => ProjectUpdateModel.fromJson(
            jsonDecode(r.jsonPayload) as Map<String, dynamic>,
            syncStatus: r.syncStatus,
          ),
        )
        .toList();
  }

  // --- Comments ---
  Future<void> upsertComment(
    UpdateCommentModel comment, {
    String? updateClientUuid,
  }) async {
    final key = comment.clientUuid != null && comment.clientUuid!.isNotEmpty
        ? 'uuid:${comment.clientUuid}'
        : 'id:${comment.id}';
    await into(cachedComments).insertOnConflictUpdate(
      CachedCommentsCompanion.insert(
        localKey: key,
        serverId: Value(comment.id > 0 ? comment.id : null),
        clientUuid: Value(comment.clientUuid),
        updateId: Value(comment.updateId > 0 ? comment.updateId : null),
        updateClientUuid: Value(updateClientUuid),
        createdAt: comment.createdAt,
        syncStatus: Value(comment.syncStatus),
        jsonPayload: jsonEncode(comment.toJson()),
      ),
    );
  }

  Future<List<UpdateCommentModel>> getCachedComments({
    int? updateId,
    String? updateClientUuid,
  }) async {
    final query = select(cachedComments)
      ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]);
    if (updateId != null && updateId > 0 && updateClientUuid != null) {
      query.where(
        (t) =>
            t.updateId.equals(updateId) |
            t.updateClientUuid.equals(updateClientUuid),
      );
    } else if (updateId != null && updateId > 0) {
      query.where((t) => t.updateId.equals(updateId));
    } else if (updateClientUuid != null) {
      query.where((t) => t.updateClientUuid.equals(updateClientUuid));
    }
    final rows = await query.get();
    return rows
        .map(
          (r) => UpdateCommentModel.fromJson(
            jsonDecode(r.jsonPayload) as Map<String, dynamic>,
            syncStatus: r.syncStatus,
          ),
        )
        .toList();
  }

  // --- Attendance ---
  Future<void> upsertAttendanceRecords(List<AttendanceRecordModel> records) async {
    await batch((b) {
      b.insertAllOnConflictUpdate(
        cachedAttendance,
        records
            .map(
              (r) => CachedAttendanceCompanion.insert(
                localKey: '${r.date}:${r.technicianId}',
                dateStr: r.date,
                technicianId: r.technicianId,
                status: r.status,
                syncStatus: Value(r.syncStatus),
                jsonPayload: jsonEncode(r.toJson()),
              ),
            )
            .toList(),
      );
    });
  }

  Future<List<AttendanceRecordModel>> getCachedAttendanceForDate(
    String dateStr,
  ) async {
    final rows = await (select(cachedAttendance)
          ..where((t) => t.dateStr.equals(dateStr)))
        .get();
    return rows
        .map(
          (r) => AttendanceRecordModel.fromJson(
            jsonDecode(r.jsonPayload) as Map<String, dynamic>,
            syncStatus: r.syncStatus,
          ),
        )
        .toList();
  }

  // --- Sync Queue ---
  Future<int> enqueueSyncItem(SyncQueueCompanion entry) =>
      into(syncQueue).insert(entry);

  Stream<List<SyncQueueData>> watchSyncQueue() {
    return (select(syncQueue)..orderBy([(t) => OrderingTerm.asc(t.id)]))
        .watch();
  }

  Stream<int> watchPendingSyncCount() {
    return watchSyncQueue().map((items) => items.length);
  }

  Future<List<SyncQueueData>> getAllQueuedItems() {
    return (select(syncQueue)..orderBy([(t) => OrderingTerm.asc(t.id)])).get();
  }

  Future<void> markSyncItemStatus(
    int id, {
    required String status,
    int? retryCount,
    String? lastError,
    DateTime? nextRetryAt,
  }) async {
    await (update(syncQueue)..where((t) => t.id.equals(id))).write(
      SyncQueueCompanion(
        status: Value(status),
        retryCount: retryCount != null ? Value(retryCount) : const Value.absent(),
        lastError: Value(lastError),
        nextRetryAt: Value(nextRetryAt),
      ),
    );
  }

  Future<void> resolveParentIdForChildren(
    String parentEntityUuid,
    int serverId,
  ) async {
    await (update(syncQueue)
          ..where((t) => t.parentEntityUuid.equals(parentEntityUuid)))
        .write(SyncQueueCompanion(resolvedParentId: Value(serverId)));
  }

  Future<void> deleteSyncItem(int id) async {
    await (delete(syncQueue)..where((t) => t.id.equals(id))).go();
  }

  Future<void> resetFailedItemsForRetry() async {
    await (update(syncQueue)..where((t) => t.status.equals('FAILED'))).write(
      const SyncQueueCompanion(
        status: Value('PENDING'),
        retryCount: Value(0),
        lastError: Value(null),
        nextRetryAt: Value(null),
      ),
    );
  }

  Future<void> clearCachedReadData() async {
    await transaction(() async {
      await delete(cachedProjects).go();
      await (delete(cachedTasks)..where((t) => t.syncStatus.equals('SYNCED'))).go();
      await (delete(cachedUpdates)..where((t) => t.syncStatus.equals('SYNCED'))).go();
      await (delete(cachedComments)..where((t) => t.syncStatus.equals('SYNCED'))).go();
    });
  }
}

final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});
