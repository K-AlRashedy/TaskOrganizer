import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import '../../core/config/connection_manager.dart';
import '../../core/database/app_database.dart';
import '../../core/models/domain_models.dart';
import '../../core/network/api_client.dart';
import '../../core/sync/sync_engine.dart';
import '../auth/auth_provider.dart';

class StagedPhotoInput {
  StagedPhotoInput({
    required this.clientUuid,
    required this.filePath,
    required this.originalBytes,
    required this.compressedBytes,
    this.photoTag = 'GENERAL',
    this.caption = '',
  });

  final String clientUuid;
  final String filePath;
  final int originalBytes;
  final int compressedBytes;
  String photoTag;
  String caption;
}

class ProjectDetailBundle {
  const ProjectDetailBundle({
    required this.project,
    required this.tasks,
    required this.updates,
  });

  final ProjectModel project;
  final List<TaskModel> tasks;
  final List<ProjectUpdateModel> updates;
}

class ProjectsRepository {
  ProjectsRepository(this._ref);

  final Ref _ref;
  static const _uuid = Uuid();

  ApiClient get _api => _ref.read(apiClientProvider);
  AppDatabase get _db => _ref.read(appDatabaseProvider);
  ConnectionStatus get _conn => _ref.read(connectionManagerProvider);

  Future<List<UserModel>> fetchTeamUsers() async {
    if (_conn.isOnline) {
      try {
        final resp = await _api.dio.get<dynamic>(
          '/users/',
          queryParameters: {'page_size': 200},
        );
        final list = _extractList(resp.data)
            .map(UserModel.fromJson)
            .toList();
        await _db.upsertUsers(list);
        return list;
      } catch (_) {}
    }
    return _db.getCachedUsers();
  }

  Future<DashboardSummaryModel> fetchDashboardSummary() async {
    if (_conn.isOnline) {
      try {
        final resp = await _api.dio.get<Map<String, dynamic>>(
          '/dashboard/summary/',
        );
        if (resp.data != null) {
          final summary = DashboardSummaryModel.fromJson(resp.data!);
          if (summary.recentUpdates.isNotEmpty) {
            await _db.upsertUpdates(summary.recentUpdates);
          }
          // Merge any offline-pending updates on top so user sees immediate feedback
          final cachedUpdates = await _db.getCachedUpdates(limit: 20);
          final pendingOnly = cachedUpdates
              .where((u) => u.syncStatus != 'SYNCED')
              .toList();
          if (pendingOnly.isNotEmpty) {
            return DashboardSummaryModel(
              date: summary.date,
              openProjectsCount: summary.openProjectsCount,
              inProgressCount: summary.inProgressCount,
              waitingPartsCount: summary.waitingPartsCount,
              waitingDecisionCount: summary.waitingDecisionCount,
              blockedCount: summary.blockedCount,
              overdueCount: summary.overdueCount,
              completedThisMonthCount: summary.completedThisMonthCount,
              totalFieldMembers: summary.totalFieldMembers,
              onDutyCount: summary.onDutyCount,
              presentCount: summary.presentCount,
              recentUpdates: [...pendingOnly, ...summary.recentUpdates],
            );
          }
          return summary;
        }
      } catch (_) {}
    }

    // Offline fallback built from Drift SQLite local cache!
    final projects = await _db.getCachedProjects();
    final updates = await _db.getCachedUpdates(limit: 12);
    final todayStr = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final fieldMembers = await _db.getCachedUsers(onlyFieldMembers: true);
    final todayAtt = await _db.getCachedAttendanceForDate(todayStr);

    int openCount = 0;
    int inProg = 0;
    int waitParts = 0;
    int waitDec = 0;
    int overdue = 0;
    int completedMonth = 0;
    final now = DateTime.now();

    for (final proj in projects) {
      if (proj.status == 'NEW' ||
          proj.status == 'IN_PROGRESS' ||
          proj.status == 'WAITING_PARTS' ||
          proj.status == 'WAITING_DECISION') {
        openCount++;
      }
      if (proj.status == 'IN_PROGRESS') inProg++;
      if (proj.status == 'WAITING_PARTS') waitParts++;
      if (proj.status == 'WAITING_DECISION') waitDec++;
      if (proj.isOverdue) overdue++;
      if (proj.status == 'COMPLETED' && proj.completedAt != null) {
        final dt = DateTime.tryParse(proj.completedAt!);
        if (dt != null && dt.year == now.year && dt.month == now.month) {
          completedMonth++;
        }
      }
    }

    final onDuty = todayAtt
        .where((a) =>
            a.status == 'PRESENT' || a.status == 'LATE' || a.status == 'ERRAND')
        .length;
    final present = todayAtt.where((a) => a.status == 'PRESENT').length;

    return DashboardSummaryModel(
      date: todayStr,
      openProjectsCount: openCount,
      inProgressCount: inProg,
      waitingPartsCount: waitParts,
      waitingDecisionCount: waitDec,
      blockedCount: waitParts + waitDec,
      overdueCount: overdue,
      completedThisMonthCount: completedMonth,
      totalFieldMembers: fieldMembers.length,
      onDutyCount: onDuty,
      presentCount: present,
      recentUpdates: updates,
    );
  }

  Future<List<ProjectModel>> fetchProjects() async {
    if (_conn.isOnline) {
      try {
        final resp = await _api.dio.get<dynamic>(
          '/projects/',
          queryParameters: {'page_size': 200},
        );
        final list = _extractList(resp.data)
            .map(ProjectModel.fromJson)
            .toList();
        await _db.upsertProjects(list);
        return list;
      } catch (_) {}
    }
    return _db.getCachedProjects();
  }

  Future<ProjectDetailBundle> fetchProjectDetail(int projectId) async {
    ProjectModel? project;
    List<TaskModel> tasks = [];
    List<ProjectUpdateModel> updates = [];

    if (_conn.isOnline) {
      try {
        final results = await Future.wait([
          _api.dio.get<Map<String, dynamic>>('/projects/$projectId/'),
          _api.dio.get<dynamic>(
            '/projects/$projectId/tasks/',
            queryParameters: {'page_size': 200},
          ),
          _api.dio.get<dynamic>(
            '/updates/',
            queryParameters: {'project': projectId, 'page_size': 100},
          ),
        ]);

        if (results[0].data is Map<String, dynamic>) {
          project =
              ProjectModel.fromJson(results[0].data as Map<String, dynamic>);
          await _db.upsertProjects([project]);
        }
        tasks = _extractList(results[1].data)
            .map(TaskModel.fromJson)
            .toList();
        await _db.replaceServerTasksForProject(projectId, tasks);

        updates = _extractList(results[2].data)
            .map(ProjectUpdateModel.fromJson)
            .toList();
        await _db.replaceServerUpdatesForProject(projectId, updates);
      } catch (_) {}
    }

    project ??= await _db.getCachedProject(projectId);
    if (project == null) {
      throw StateError('Project #$projectId not found in cache or server.');
    }
    // Always read merged local + synced tasks & updates from Drift so offline items appear seamlessly!
    tasks = await _db.getCachedTasksForProject(projectId);
    updates = await _db.getCachedUpdates(projectId: projectId, limit: 100);

    // Attach any offline-pending comments onto matching updates
    final mergedUpdates = <ProjectUpdateModel>[];
    for (final u in updates) {
      final cachedComments = await _db.getCachedComments(
        updateId: u.id > 0 ? u.id : null,
        updateClientUuid: u.clientUuid,
      );
      final existingUuids =
          u.comments.map((c) => c.clientUuid).whereType<String>().toSet();
      final pendingExtra = cachedComments
          .where((c) =>
              c.syncStatus != 'SYNCED' &&
              (c.clientUuid == null || !existingUuids.contains(c.clientUuid)))
          .toList();
      if (pendingExtra.isNotEmpty) {
        mergedUpdates.add(
          ProjectUpdateModel(
            id: u.id,
            clientUuid: u.clientUuid,
            projectId: u.projectId,
            projectCode: u.projectCode,
            projectTitle: u.projectTitle,
            projectLocation: u.projectLocation,
            taskId: u.taskId,
            taskTitle: u.taskTitle,
            author: u.author,
            authorName: u.authorName,
            editedBy: u.editedBy,
            editedByName: u.editedByName,
            updateType: u.updateType,
            description: u.description,
            locationNote: u.locationNote,
            happenedAt: u.happenedAt,
            createdAt: u.createdAt,
            updatedAt: u.updatedAt,
            photos: u.photos,
            comments: [...u.comments, ...pendingExtra],
            commentsCount: u.comments.length + pendingExtra.length,
            syncStatus: u.syncStatus,
          ),
        );
      } else {
        mergedUpdates.add(u);
      }
    }

    return ProjectDetailBundle(
      project: project,
      tasks: tasks,
      updates: mergedUpdates,
    );
  }

  Future<ProjectModel> createProject(Map<String, dynamic> payload) async {
    final resp = await _api.dio.post<Map<String, dynamic>>(
      '/projects/',
      data: payload,
    );
    final created = ProjectModel.fromJson(resp.data!);
    await _db.upsertProjects([created]);
    return created;
  }

  Future<ProjectModel> updateProjectStatus({
    required int projectId,
    required String status,
    String? blockerReason,
  }) async {
    final resp = await _api.dio.patch<Map<String, dynamic>>(
      '/projects/$projectId/',
      data: {
        'status': status,
        if (blockerReason != null) 'blocker_reason': blockerReason,
      },
    );
    final updated = ProjectModel.fromJson(resp.data!);
    await _db.upsertProjects([updated]);
    return updated;
  }

  /// Creates a task online or queues it offline with client_uuid. Returns true if synced online.
  Future<bool> createTask({
    required int projectId,
    required String title,
    String description = '',
    required String stage,
    int weight = 1,
    String? dueDate,
    List<int> assignedToIds = const [],
  }) async {
    final clientUuid = _uuid.v4();
    final payload = <String, dynamic>{
      'client_uuid': clientUuid,
      'project': projectId,
      'title': title.trim(),
      if (description.trim().isNotEmpty) 'description': description.trim(),
      'stage': stage,
      'status': 'TODO',
      'weight': weight,
      if (dueDate != null && dueDate.isNotEmpty) 'due_date': dueDate,
      if (assignedToIds.isNotEmpty) 'assigned_to': assignedToIds,
    };

    if (_conn.isOnline) {
      try {
        final resp = await _api.dio.post<Map<String, dynamic>>(
          '/projects/$projectId/tasks/',
          data: payload,
        );
        if (resp.data != null) {
          await _db.upsertTask(
            TaskModel.fromJson(resp.data!, syncStatus: 'SYNCED'),
          );
          return true;
        }
      } catch (_) {}
    }

    // Offline fallback
    final localTask = TaskModel(
      id: -DateTime.now().millisecondsSinceEpoch,
      clientUuid: clientUuid,
      projectId: projectId,
      title: title.trim(),
      description: '',
      stage: stage,
      status: 'TODO',
      weight: weight,
      order: 999,
      dueDate: dueDate,
      syncStatus: 'PENDING',
    );
    await _db.upsertTask(localTask);
    await _db.enqueueSyncItem(
      SyncQueueCompanion.insert(
        entityUuid: clientUuid,
        actionType: SyncActionTypes.createTask,
        payloadJson: jsonEncode(payload),
      ),
    );
    return false;
  }

  /// Toggles task status (DONE <-> TODO) online or queues offline. Returns true if synced online.
  Future<bool> toggleTaskStatus(TaskModel task) async {
    final nextStatus = task.isDone ? 'TODO' : 'DONE';
    final optimistic = task.copyWith(status: nextStatus, syncStatus: 'PENDING');
    await _db.upsertTask(optimistic);

    if (_conn.isOnline && task.id > 0) {
      try {
        final resp = await _api.dio.patch<Map<String, dynamic>>(
          '/tasks/${task.id}/',
          data: {'status': nextStatus},
        );
        if (resp.data != null) {
          final synced = TaskModel.fromJson(resp.data!, syncStatus: 'SYNCED');
          await _db.upsertTask(synced);
          return true;
        }
      } catch (_) {}
    }

    await _db.enqueueSyncItem(
      SyncQueueCompanion.insert(
        entityUuid: task.clientUuid ?? _uuid.v4(),
        actionType: SyncActionTypes.updateTaskStatus,
        payloadJson: jsonEncode({
          'task_id': task.id,
          'project_id': task.projectId,
          'status': nextStatus,
        }),
      ),
    );
    return false;
  }

  /// Submits a Field Project Update + optional WebP compressed photos.
  /// Works seamlessly online OR completely offline with parent-child UUID dependency tracking!
  /// Returns true if everything synced online immediately, false if queued offline.
  Future<bool> submitProjectUpdate({
    required ProjectModel project,
    int? taskId,
    String? taskTitle,
    required String updateType,
    required String description,
    required String locationNote,
    required List<StagedPhotoInput> photos,
  }) async {
    final currentUser = _ref.read(authProvider).user;
    final updateUuid = _uuid.v4();
    final happenedAt = DateTime.now().toUtc().toIso8601String();

    final updatePayload = <String, dynamic>{
      'client_uuid': updateUuid,
      'project': project.id,
      if (taskId != null) 'task': taskId,
      'update_type': updateType,
      'description': description.trim(),
      'location_note': locationNote.trim(),
      'happened_at': happenedAt,
    };

    if (_conn.isOnline) {
      try {
        final resp = await _api.dio.post<Map<String, dynamic>>(
          '/updates/',
          data: updatePayload,
        );
        if (resp.data != null) {
          final serverUpdate =
              ProjectUpdateModel.fromJson(resp.data!, syncStatus: 'SYNCED');
          await _db.upsertUpdates([serverUpdate]);

          bool allPhotosUploaded = true;
          for (final photo in photos) {
            try {
              final formData = FormData.fromMap({
                'client_uuid': photo.clientUuid,
                'photo_tag': photo.photoTag,
                'caption': photo.caption,
                'image': await MultipartFile.fromFile(
                  photo.filePath,
                  filename: p.basename(photo.filePath),
                ),
              });
              await _api.dio.post(
                '/updates/${serverUpdate.id}/photos/',
                data: formData,
              );
            } catch (_) {
              allPhotosUploaded = false;
              await _db.enqueueSyncItem(
                SyncQueueCompanion.insert(
                  entityUuid: photo.clientUuid,
                  actionType: SyncActionTypes.uploadPhoto,
                  parentEntityUuid: Value(updateUuid),
                  resolvedParentId: Value(serverUpdate.id),
                  localFilePath: Value(photo.filePath),
                  payloadJson: jsonEncode({
                    'update_id': serverUpdate.id,
                    'photo_tag': photo.photoTag,
                    'caption': photo.caption,
                    'local_path': photo.filePath,
                  }),
                ),
              );
            }
          }
          return allPhotosUploaded;
        }
      } catch (_) {}
    }

    // Full Offline Path: cache locally so it appears immediately on Timeline & Dashboard, then enqueue!
    final localPhotos = photos
        .map(
          (ph) => UpdatePhotoModel(
            clientUuid: ph.clientUuid,
            localPath: ph.filePath,
            photoTag: ph.photoTag,
            caption: ph.caption,
          ),
        )
        .toList();

    final localUpdate = ProjectUpdateModel(
      id: -DateTime.now().millisecondsSinceEpoch,
      clientUuid: updateUuid,
      projectId: project.id,
      projectCode: project.code,
      projectTitle: project.title,
      projectLocation: project.location,
      taskId: taskId,
      taskTitle: taskTitle,
      author: currentUser,
      authorName: currentUser?.displayName ?? 'Field User',
      updateType: updateType,
      description: description.trim(),
      locationNote: locationNote.trim(),
      happenedAt: happenedAt,
      photos: localPhotos,
      syncStatus: 'PENDING',
    );
    await _db.upsertUpdates([localUpdate]);

    await _db.enqueueSyncItem(
      SyncQueueCompanion.insert(
        entityUuid: updateUuid,
        actionType: SyncActionTypes.createUpdate,
        payloadJson: jsonEncode(updatePayload),
      ),
    );

    for (final ph in photos) {
      await _db.enqueueSyncItem(
        SyncQueueCompanion.insert(
          entityUuid: ph.clientUuid,
          actionType: SyncActionTypes.uploadPhoto,
          parentEntityUuid: Value(updateUuid),
          localFilePath: Value(ph.filePath),
          payloadJson: jsonEncode({
            'photo_tag': ph.photoTag,
            'caption': ph.caption,
            'local_path': ph.filePath,
          }),
        ),
      );
    }
    return false;
  }

  /// Posts a comment (supports @mentions) online or queues offline. Returns true if synced online.
  Future<bool> postComment({
    required ProjectUpdateModel update,
    required String body,
  }) async {
    final currentUser = _ref.read(authProvider).user;
    final commentUuid = _uuid.v4();
    final trimmed = body.trim();

    if (_conn.isOnline && update.id > 0) {
      try {
        final resp = await _api.dio.post<Map<String, dynamic>>(
          '/updates/${update.id}/comments/',
          data: {
            'client_uuid': commentUuid,
            'body': trimmed,
          },
        );
        if (resp.data != null) {
          final saved = UpdateCommentModel.fromJson(
            resp.data!,
            syncStatus: 'SYNCED',
          );
          await _db.upsertComment(saved, updateClientUuid: update.clientUuid);
          return true;
        }
      } catch (_) {}
    }

    final localComment = UpdateCommentModel(
      id: -DateTime.now().millisecondsSinceEpoch,
      clientUuid: commentUuid,
      updateId: update.id,
      author: currentUser,
      authorName: currentUser?.displayName ?? 'User',
      body: trimmed,
      createdAt: DateTime.now().toUtc().toIso8601String(),
      syncStatus: 'PENDING',
    );
    await _db.upsertComment(localComment, updateClientUuid: update.clientUuid);
    await _db.enqueueSyncItem(
      SyncQueueCompanion.insert(
        entityUuid: commentUuid,
        actionType: SyncActionTypes.createComment,
        parentEntityUuid: Value(update.clientUuid),
        resolvedParentId: Value(update.id > 0 ? update.id : null),
        payloadJson: jsonEncode({
          if (update.id > 0) 'update_id': update.id,
          'body': trimmed,
        }),
      ),
    );
    return false;
  }

  Future<void> editProjectUpdate(int updateId, String description) async {
    final resp = await _api.dio.patch<Map<String, dynamic>>(
      '/updates/$updateId/',
      data: {'description': description.trim()},
    );
    if (resp.data != null) {
      final updated =
          ProjectUpdateModel.fromJson(resp.data!, syncStatus: 'SYNCED');
      await _db.upsertUpdates([updated]);
    }
  }

  Future<void> deleteProjectUpdate(int updateId) async {
    try {
      await _api.dio.delete('/updates/$updateId/');
    } on DioException catch (e) {
      // If already deleted on the server (404), clean up the stale local cache row
      if (e.response?.statusCode != 404) rethrow;
    }
    await _db.deleteCachedUpdateByServerId(updateId);
  }

  Future<void> assignTaskMembers(int taskId, List<int> assignedToIds) async {
    final resp = await _api.dio.patch<Map<String, dynamic>>(
      '/tasks/$taskId/',
      data: {'assigned_to': assignedToIds},
    );
    if (resp.data != null) {
      await _db.upsertTask(
        TaskModel.fromJson(resp.data!, syncStatus: 'SYNCED'),
      );
    }
  }

  Future<List<TaskModel>> fetchMyTasks({
    int? assigneeId,
    bool allForSupervisor = false,
  }) async {
    final query = <String, dynamic>{'page_size': 200};
    if (assigneeId != null) {
      query['assignee'] = assigneeId;
    } else if (!allForSupervisor) {
      query['mine'] = 1;
    }
    final resp = await _api.dio.get('/tasks/', queryParameters: query);
    return _extractList(resp.data).map(TaskModel.fromJson).toList();
  }

  Future<List<SideTaskModel>> fetchSideTasks({
    String? status,
    bool mine = false,
  }) async {
    final query = <String, dynamic>{};
    if (status != null && status.isNotEmpty) query['status'] = status;
    if (mine) query['mine'] = 1;
    final resp = await _api.dio.get('/side-tasks/', queryParameters: query);
    return _extractList(resp.data).map(SideTaskModel.fromJson).toList();
  }

  Future<SideTaskModel> createSideTask({
    required String title,
    String source = '',
    String description = '',
    String whatHappened = '',
    String priority = 'MEDIUM',
    List<int> assignedToIds = const [],
  }) async {
    final resp = await _api.dio.post<Map<String, dynamic>>(
      '/side-tasks/',
      data: {
        'title': title.trim(),
        'source': source.trim(),
        'description': description.trim(),
        'what_happened': whatHappened.trim(),
        'priority': priority,
        if (assignedToIds.isNotEmpty) 'assigned_to': assignedToIds,
      },
    );
    return SideTaskModel.fromJson(resp.data!);
  }

  Future<SideTaskModel> updateSideTask(
    int id,
    Map<String, dynamic> data,
  ) async {
    final resp = await _api.dio.patch<Map<String, dynamic>>(
      '/side-tasks/$id/',
      data: data,
    );
    return SideTaskModel.fromJson(resp.data!);
  }

  Future<void> deleteSideTask(int id) async {
    await _api.dio.delete('/side-tasks/$id/');
  }

  Future<SideTaskUpdateModel> addSideTaskFollowup({
    required int sideTaskId,
    required String body,
    List<String> photoPaths = const [],
  }) async {
    if (photoPaths.isEmpty) {
      final resp = await _api.dio.post<Map<String, dynamic>>(
        '/side-tasks/$sideTaskId/updates/',
        data: {'body': body.trim()},
      );
      return SideTaskUpdateModel.fromJson(resp.data!);
    }
    final files = <MultipartFile>[];
    for (final path in photoPaths) {
      files.add(
        await MultipartFile.fromFile(path, filename: p.basename(path)),
      );
    }
    final formData = FormData.fromMap({
      'body': body.trim(),
      'photos': files,
    });
    final resp = await _api.dio.post<Map<String, dynamic>>(
      '/side-tasks/$sideTaskId/updates/',
      data: formData,
    );
    return SideTaskUpdateModel.fromJson(resp.data!);
  }

  Future<void> editSideTaskUpdate(int updateId, String body) async {
    await _api.dio.patch(
      '/side-task-updates/$updateId/',
      data: {'body': body.trim()},
    );
  }

  Future<void> deleteSideTaskUpdate(int updateId) async {
    await _api.dio.delete('/side-task-updates/$updateId/');
  }

  List<Map<String, dynamic>> _extractList(dynamic data) {
    if (data is List) {
      return data.whereType<Map<String, dynamic>>().toList();
    }
    if (data is Map<String, dynamic> && data['results'] is List) {
      return (data['results'] as List<dynamic>)
          .whereType<Map<String, dynamic>>()
          .toList();
    }
    return [];
  }
}

final projectsRepositoryProvider = Provider<ProjectsRepository>((ref) {
  return ProjectsRepository(ref);
});

final teamUsersProvider = FutureProvider<List<UserModel>>((ref) async {
  return ref.read(projectsRepositoryProvider).fetchTeamUsers();
});

final dashboardSummaryProvider =
    FutureProvider<DashboardSummaryModel>((ref) async {
  return ref.read(projectsRepositoryProvider).fetchDashboardSummary();
});

final projectsListProvider = FutureProvider<List<ProjectModel>>((ref) async {
  return ref.read(projectsRepositoryProvider).fetchProjects();
});

final projectDetailProvider =
    FutureProvider.family<ProjectDetailBundle, int>((ref, projectId) async {
  return ref.read(projectsRepositoryProvider).fetchProjectDetail(projectId);
});

final myTasksProvider =
    FutureProvider.family<List<TaskModel>, int?>((ref, assigneeId) async {
  return ref
      .read(projectsRepositoryProvider)
      .fetchMyTasks(assigneeId: assigneeId);
});

final allTasksForHubProvider = FutureProvider.family<
    ({List<TaskModel> projectTasks, List<SideTaskModel> sideTasks}),
    ({int? assigneeId, bool allForSupervisor})>((ref, params) async {
  final repo = ref.read(projectsRepositoryProvider);
  final results = await Future.wait([
    repo.fetchMyTasks(
      assigneeId: params.assigneeId,
      allForSupervisor: params.allForSupervisor,
    ),
    repo.fetchSideTasks(
      mine: !params.allForSupervisor && params.assigneeId == null,
    ),
  ]);
  final projTasks = results[0] as List<TaskModel>;
  var sideTasks = results[1] as List<SideTaskModel>;
  if (params.assigneeId != null) {
    final targetId = params.assigneeId!;
    sideTasks = sideTasks
        .where(
          (s) =>
              s.assignedTo.any((u) => u.id == targetId) ||
              s.createdBy?.id == targetId,
        )
        .toList();
  }
  return (projectTasks: projTasks, sideTasks: sideTasks);
});

final sideTasksProvider = FutureProvider<List<SideTaskModel>>((ref) async {
  return ref.read(projectsRepositoryProvider).fetchSideTasks();
});
