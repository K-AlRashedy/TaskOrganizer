import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../config/connection_manager.dart';
import '../database/app_database.dart';
import '../models/domain_models.dart';
import '../network/api_client.dart';

class SyncActionTypes {
  SyncActionTypes._();
  static const String createTask = 'CREATE_TASK';
  static const String updateTaskStatus = 'UPDATE_TASK_STATUS';
  static const String createUpdate = 'CREATE_UPDATE';
  static const String uploadPhoto = 'UPLOAD_PHOTO';
  static const String createComment = 'CREATE_COMMENT';
  static const String bulkAttendance = 'BULK_ATTENDANCE';
}

class SyncEngineState {
  const SyncEngineState({
    this.isSyncing = false,
    this.lastSyncedAt,
    this.lastSyncSummary,
  });

  final bool isSyncing;
  final DateTime? lastSyncedAt;
  final String? lastSyncSummary;

  SyncEngineState copyWith({
    bool? isSyncing,
    DateTime? lastSyncedAt,
    String? lastSyncSummary,
  }) {
    return SyncEngineState(
      isSyncing: isSyncing ?? this.isSyncing,
      lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
      lastSyncSummary: lastSyncSummary ?? this.lastSyncSummary,
    );
  }
}

/// Offline-First Ordered Sync Engine:
/// - Processes SyncQueue respecting parent-child UUID dependencies (CREATE_UPDATE -> UPLOAD_PHOTO / CREATE_COMMENT).
/// - Triggers automatically on app resume, connectivity restoration, and periodic exponential backoff.
/// - Safe against duplicates via backend client_uuid idempotency (200 OK / 201 Created).
class SyncEngine extends StateNotifier<SyncEngineState> {
  SyncEngine({
    required AppDatabase db,
    required ApiClient apiClient,
    required ConnectionManager connectionManager,
    void Function()? onDataSynced,
  })  : _db = db,
        _apiClient = apiClient,
        _connectionManager = connectionManager,
        _onDataSynced = onDataSynced,
        super(const SyncEngineState()) {
    _startListeners();
  }

  final AppDatabase _db;
  final ApiClient _apiClient;
  final ConnectionManager _connectionManager;
  final void Function()? _onDataSynced;

  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;
  Timer? _periodicTimer;
  AppLifecycleListener? _lifecycleListener;
  bool _running = false;

  static const _backoffSeconds = [5, 15, 45, 120, 300];
  static const _maxRetries = 5;

  void _startListeners() {
    _connectivitySub =
        Connectivity().onConnectivityChanged.listen((results) async {
      final hasTransport =
          results.any((r) => r != ConnectivityResult.none);
      if (hasTransport) {
        final mode = await _connectionManager.resolveActiveEndpoint();
        if (mode == ConnectionMode.lan || mode == ConnectionMode.remote) {
          unawaited(syncNow());
        }
      } else {
        _connectionManager.markOffline();
      }
    });

    _periodicTimer = Timer.periodic(const Duration(seconds: 45), (_) async {
      final queued = await _db.getAllQueuedItems();
      if (queued.isNotEmpty) {
        unawaited(syncNow());
      }
    });

    try {
      _lifecycleListener = AppLifecycleListener(
        onResume: () async {
          await _connectionManager.resolveActiveEndpoint();
          unawaited(syncNow());
        },
      );
    } catch (_) {
      // Safe no-op in non-widget unit test environments
    }
  }

  @override
  void dispose() {
    _connectivitySub?.cancel();
    _periodicTimer?.cancel();
    _lifecycleListener?.dispose();
    super.dispose();
  }

  /// Processes all eligible queued outbox entries sequentially in FIFO dependency order.
  Future<int> syncNow({bool forceRetryAll = false}) async {
    if (_running) return 0;
    _running = true;
    state = state.copyWith(isSyncing: true);
    int syncedCount = 0;

    try {
      if (forceRetryAll) {
        await _db.resetFailedItemsForRetry();
      }

      if (!_connectionManager.currentStatus.isOnline) {
        final mode = await _connectionManager.resolveActiveEndpoint();
        if (mode == ConnectionMode.offline) {
          return 0;
        }
      }

      final items = await _db.getAllQueuedItems();
      final now = DateTime.now();

      for (final item in items) {
        if (!forceRetryAll && item.status == 'FAILED') {
          continue;
        }
        if (!forceRetryAll &&
            item.nextRetryAt != null &&
            item.nextRetryAt!.isAfter(now)) {
          continue;
        }

        // Wait for parent entity if dependent item hasn't resolved parent server ID yet
        final freshItems = await _db.getAllQueuedItems();
        final current =
            freshItems.where((e) => e.id == item.id).firstOrNull;
        if (current == null) continue;

        if (current.parentEntityUuid != null &&
            current.resolvedParentId == null) {
          // Check if parent already has a cached serverId
          final parentServerId =
              await _lookupParentUpdateId(current.parentEntityUuid!);
          if (parentServerId == null) {
            // Parent hasn't synced yet — skip for now without penalizing retryCount
            continue;
          }
          await _db.resolveParentIdForChildren(
            current.parentEntityUuid!,
            parentServerId,
          );
        }

        final latest = (await _db.getAllQueuedItems())
            .where((e) => e.id == item.id)
            .firstOrNull;
        if (latest == null) continue;

        await _db.markSyncItemStatus(latest.id, status: 'SYNCING');

        try {
          await _dispatchItem(latest);
          await _db.deleteSyncItem(latest.id);
          syncedCount++;
        } on DioException catch (e) {
          final statusCode = e.response?.statusCode;
          final isClientValidationErr =
              statusCode != null && statusCode >= 400 && statusCode < 500 && statusCode != 401 && statusCode != 408;

          final nextRetries = latest.retryCount + 1;
          final errText = e.response?.data?.toString() ?? e.message ?? e.type.name;

          if (isClientValidationErr || nextRetries >= _maxRetries) {
            await _db.markSyncItemStatus(
              latest.id,
              status: 'FAILED',
              retryCount: nextRetries,
              lastError: errText,
              nextRetryAt: null,
            );
          } else {
            final delaySec = _backoffSeconds[
                (nextRetries - 1).clamp(0, _backoffSeconds.length - 1)];
            await _db.markSyncItemStatus(
              latest.id,
              status: 'PENDING',
              retryCount: nextRetries,
              lastError: errText,
              nextRetryAt: DateTime.now().add(Duration(seconds: delaySec)),
            );
          }
        } catch (e) {
          await _db.markSyncItemStatus(
            latest.id,
            status: 'FAILED',
            retryCount: latest.retryCount + 1,
            lastError: e.toString(),
          );
        }
      }

      if (syncedCount > 0) {
        state = state.copyWith(
          lastSyncedAt: DateTime.now(),
          lastSyncSummary: 'Synced $syncedCount item(s)',
        );
        _onDataSynced?.call();
      }
    } finally {
      _running = false;
      state = state.copyWith(isSyncing: false);
    }

    return syncedCount;
  }

  Future<void> retrySingleItem(int queueId) async {
    await _db.markSyncItemStatus(
      queueId,
      status: 'PENDING',
      retryCount: 0,
      lastError: null,
      nextRetryAt: null,
    );
    await syncNow();
  }

  Future<int?> _lookupParentUpdateId(String parentUuid) async {
    final row = await (_db.select(_db.cachedUpdates)
          ..where((t) => t.clientUuid.equals(parentUuid)))
        .getSingleOrNull();
    return row?.serverId;
  }

  Future<void> _dispatchItem(SyncQueueData item) async {
    final payload = jsonDecode(item.payloadJson) as Map<String, dynamic>;

    switch (item.actionType) {
      case SyncActionTypes.createTask:
        final projectId = payload['project'];
        final resp = await _apiClient.dio.post<Map<String, dynamic>>(
          '/projects/$projectId/tasks/',
          data: payload,
        );
        if (resp.data != null) {
          final task = TaskModel.fromJson(resp.data!, syncStatus: 'SYNCED');
          await _db.upsertTask(task);
        }
        break;

      case SyncActionTypes.updateTaskStatus:
        final taskId = payload['task_id'];
        final resp = await _apiClient.dio.patch<Map<String, dynamic>>(
          '/tasks/$taskId/',
          data: {'status': payload['status']},
        );
        if (resp.data != null) {
          final task = TaskModel.fromJson(resp.data!, syncStatus: 'SYNCED');
          await _db.upsertTask(task);
        }
        break;

      case SyncActionTypes.createUpdate:
        final resp = await _apiClient.dio.post<Map<String, dynamic>>(
          '/updates/',
          data: payload,
        );
        if (resp.data != null) {
          final serverUpdate =
              ProjectUpdateModel.fromJson(resp.data!, syncStatus: 'SYNCED');
          await _db.upsertUpdates([serverUpdate]);
          // Propagate resolved server update ID to queued child photos & comments!
          await _db.resolveParentIdForChildren(
            item.entityUuid,
            serverUpdate.id,
          );
        }
        break;

      case SyncActionTypes.uploadPhoto:
        final updateId = item.resolvedParentId ?? (payload['update_id'] as int?);
        if (updateId == null || updateId <= 0) {
          throw StateError('Waiting for parent project update to sync first.');
        }
        final filePath = item.localFilePath ?? payload['local_path']?.toString();
        if (filePath == null || !await File(filePath).exists()) {
          throw StateError('Compressed photo file not found on device.');
        }

        final formData = FormData.fromMap({
          'client_uuid': item.entityUuid,
          'photo_tag': payload['photo_tag'] ?? 'GENERAL',
          'caption': payload['caption'] ?? '',
          'image': await MultipartFile.fromFile(
            filePath,
            filename: p.basename(filePath),
          ),
        });
        await _apiClient.dio.post(
          '/updates/$updateId/photos/',
          data: formData,
        );
        break;

      case SyncActionTypes.createComment:
        final updateId = item.resolvedParentId ?? (payload['update_id'] as int?);
        if (updateId == null || updateId <= 0) {
          throw StateError('Waiting for parent project update to sync first.');
        }
        final resp = await _apiClient.dio.post<Map<String, dynamic>>(
          '/updates/$updateId/comments/',
          data: {
            'client_uuid': item.entityUuid,
            'body': payload['body'],
            if (payload['mentioned_users'] != null)
              'mentioned_users': payload['mentioned_users'],
          },
        );
        if (resp.data != null) {
          final saved = UpdateCommentModel.fromJson(
            resp.data!,
            syncStatus: 'SYNCED',
          );
          await _db.upsertComment(
            saved,
            updateClientUuid: item.parentEntityUuid,
          );
        }
        break;

      case SyncActionTypes.bulkAttendance:
        final resp = await _apiClient.dio.post<Map<String, dynamic>>(
          '/attendance/bulk-upsert/',
          data: payload,
        );
        if (resp.data != null && resp.data!['records'] is List) {
          final records = (resp.data!['records'] as List<dynamic>)
              .whereType<Map<String, dynamic>>()
              .map((m) => AttendanceRecordModel.fromJson(m, syncStatus: 'SYNCED'))
              .toList();
          await _db.upsertAttendanceRecords(records);
        }
        break;
    }
  }
}

final syncEngineProvider =
    StateNotifierProvider<SyncEngine, SyncEngineState>((ref) {
  return SyncEngine(
    db: ref.watch(appDatabaseProvider),
    apiClient: ref.watch(apiClientProvider),
    connectionManager: ref.read(connectionManagerProvider.notifier),
  );
});

final syncQueueStreamProvider = StreamProvider<List<SyncQueueData>>((ref) {
  return ref.watch(appDatabaseProvider).watchSyncQueue();
});

final pendingSyncCountProvider = StreamProvider<int>((ref) {
  return ref.watch(appDatabaseProvider).watchPendingSyncCount();
});
