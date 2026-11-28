import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/config/app_preferences.dart';
import '../../core/config/connection_manager.dart';
import '../../core/network/api_client.dart';
import '../auth/auth_provider.dart';
import 'chat_models.dart';

class PendingOutboxMessage {
  const PendingOutboxMessage({
    required this.localId,
    required this.roomId,
    required this.body,
    required this.createdAt,
    this.referencedProjectId,
    this.referencedUpdateId,
    this.replyToId,
    this.imageFilePath,
  });

  final String localId;
  final int roomId;
  final String body;
  final String createdAt;
  final int? referencedProjectId;
  final int? referencedUpdateId;
  final int? replyToId;
  final String? imageFilePath;

  Map<String, dynamic> toJson() => {
        'local_id': localId,
        'room_id': roomId,
        'body': body,
        'created_at': createdAt,
        'referenced_project_id': referencedProjectId,
        'referenced_update_id': referencedUpdateId,
        'reply_to_id': replyToId,
        'image_file_path': imageFilePath,
      };

  factory PendingOutboxMessage.fromJson(Map<String, dynamic> j) =>
      PendingOutboxMessage(
        localId: j['local_id']?.toString() ?? '',
        roomId: (j['room_id'] as num?)?.toInt() ?? 0,
        body: j['body']?.toString() ?? '',
        createdAt: j['created_at']?.toString() ?? '',
        referencedProjectId: (j['referenced_project_id'] as num?)?.toInt(),
        referencedUpdateId: (j['referenced_update_id'] as num?)?.toInt(),
        replyToId: (j['reply_to_id'] as num?)?.toInt(),
        imageFilePath: j['image_file_path']?.toString(),
      );
}

class ChatRepository {
  ChatRepository(this._api, this._prefs);

  final ApiClient _api;
  final SharedPreferences _prefs;

  static const _cacheRoomsKey = 'chat_cache_rooms_v1';
  static const _outboxKey = 'chat_pending_outbox_v1';

  String _roomCacheKey(int roomId) => 'chat_cache_msgs_$roomId';

  Map<String, dynamic>? loadCachedRoomsRaw() {
    final raw = _prefs.getString(_cacheRoomsKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      return jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  List<ChatMessageModel> loadCachedMessages(int roomId) {
    final raw = _prefs.getString(_roomCacheKey(roomId));
    if (raw == null || raw.isEmpty) return const [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .whereType<Map<String, dynamic>>()
          .map(ChatMessageModel.fromJson)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> saveCachedMessages(int roomId, List<ChatMessageModel> msgs) async {
    try {
      final trimmed = msgs.length > 60 ? msgs.sublist(msgs.length - 60) : msgs;
      await _prefs.setString(
        _roomCacheKey(roomId),
        jsonEncode(trimmed.map((m) => m.toJson()).toList()),
      );
    } catch (_) {}
  }

  List<PendingOutboxMessage> loadOutbox() {
    final raw = _prefs.getString(_outboxKey);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .whereType<Map<String, dynamic>>()
          .map(PendingOutboxMessage.fromJson)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> saveOutbox(List<PendingOutboxMessage> items) async {
    await _prefs.setString(
      _outboxKey,
      jsonEncode(items.map((e) => e.toJson()).toList()),
    );
  }

  Future<void> enqueueOfflineMessage(PendingOutboxMessage item) async {
    final current = [...loadOutbox(), item];
    await saveOutbox(current);
  }

  Future<int> flushOutbox() async {
    final pending = loadOutbox();
    if (pending.isEmpty) return 0;
    final remaining = <PendingOutboxMessage>[];
    int sentCount = 0;

    for (final item in pending) {
      try {
        await sendMessageOnline(
          roomId: item.roomId,
          body: item.body,
          referencedProjectId: item.referencedProjectId,
          referencedUpdateId: item.referencedUpdateId,
          replyToId: item.replyToId,
          imageFilePath: item.imageFilePath,
        );
        sentCount++;
      } catch (_) {
        remaining.add(item);
      }
    }
    await saveOutbox(remaining);
    return sentCount;
  }

  Future<({
    List<ChatRoomModel> rooms,
    List<ChatMemberModel> teamMembers,
    int totalUnread,
    ChatMutePrefs mutePrefs,
  })> fetchRooms() async {
    final resp = await _api.dio.get<Map<String, dynamic>>('/chat/rooms/');
    final data = resp.data ?? const {};
    try {
      await _prefs.setString(_cacheRoomsKey, jsonEncode(data));
    } catch (_) {}
    return _parseRoomsData(data);
  }

  ({
    List<ChatRoomModel> rooms,
    List<ChatMemberModel> teamMembers,
    int totalUnread,
    ChatMutePrefs mutePrefs,
  }) _parseRoomsData(Map<String, dynamic> data) {
    final rooms = ((data['rooms'] as List<dynamic>?) ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(ChatRoomModel.fromJson)
        .toList();
    final members = ((data['team_members'] as List<dynamic>?) ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(ChatMemberModel.fromJson)
        .toList();
    final totalUnread = (data['total_unread'] as num?)?.toInt() ?? 0;
    final mutePrefs = data['mute_preferences'] is Map<String, dynamic>
        ? ChatMutePrefs.fromJson(data['mute_preferences'] as Map<String, dynamic>)
        : const ChatMutePrefs();
    return (
      rooms: rooms,
      teamMembers: members,
      totalUnread: totalUnread,
      mutePrefs: mutePrefs,
    );
  }

  Future<ChatRoomModel> startDirectChat(int userId) async {
    final resp = await _api.dio.post<Map<String, dynamic>>(
      '/chat/direct/',
      data: {'user_id': userId},
    );
    return ChatRoomModel.fromJson(resp.data ?? const {});
  }

  Future<({ChatRoomModel room, List<ChatMessageModel> messages})> fetchMessages(
    int roomId, {
    int afterId = 0,
  }) async {
    final resp = await _api.dio.get<Map<String, dynamic>>(
      '/chat/rooms/$roomId/messages/',
      queryParameters: {
        if (afterId > 0) 'after_id': afterId,
        'limit': 60,
      },
    );
    final data = resp.data ?? const {};
    final room = ChatRoomModel.fromJson(
      (data['room'] as Map<String, dynamic>?) ?? const {},
    );
    final msgs = ((data['messages'] as List<dynamic>?) ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(ChatMessageModel.fromJson)
        .toList();
    return (room: room, messages: msgs);
  }

  Future<ChatMessageModel> sendMessageOnline({
    required int roomId,
    String body = '',
    int? referencedProjectId,
    int? referencedUpdateId,
    int? replyToId,
    String? imageFilePath,
  }) async {
    final Object payload;
    if (imageFilePath != null && imageFilePath.isNotEmpty) {
      payload = FormData.fromMap({
        'body': body,
        if (referencedProjectId != null)
          'referenced_project': referencedProjectId,
        if (referencedUpdateId != null) 'referenced_update': referencedUpdateId,
        if (replyToId != null) 'reply_to': replyToId,
        'image': await MultipartFile.fromFile(imageFilePath),
      });
    } else {
      payload = {
        'body': body,
        if (referencedProjectId != null)
          'referenced_project': referencedProjectId,
        if (referencedUpdateId != null) 'referenced_update': referencedUpdateId,
        if (replyToId != null) 'reply_to': replyToId,
      };
    }

    final resp = await _api.dio.post<Map<String, dynamic>>(
      '/chat/rooms/$roomId/messages/',
      data: payload,
    );
    return ChatMessageModel.fromJson(resp.data ?? const {});
  }

  Future<bool> toggleRoomMute(int roomId, bool isMuted) async {
    final resp = await _api.dio.post<Map<String, dynamic>>(
      '/chat/rooms/$roomId/mute/',
      data: {'is_muted': isMuted},
    );
    return resp.data?['is_muted'] == true;
  }

  Future<ChatReferenceOptions> fetchReferenceOptions() async {
    final resp = await _api.dio.get<Map<String, dynamic>>(
      '/chat/reference-options/',
    );
    return ChatReferenceOptions.fromJson(resp.data ?? const {});
  }

  Future<ChatMutePrefs> updateMutePrefs(Map<String, bool> patch) async {
    final resp = await _api.dio.patch<Map<String, dynamic>>(
      '/notifications/preferences/',
      data: patch,
    );
    return ChatMutePrefs.fromJson(resp.data ?? const {});
  }
}

final chatRepositoryProvider = Provider<ChatRepository>((ref) {
  return ChatRepository(
    ref.read(apiClientProvider),
    ref.read(sharedPreferencesProvider),
  );
});

class ChatRoomsState {
  const ChatRoomsState({
    this.rooms = const [],
    this.teamMembers = const [],
    this.totalUnread = 0,
    this.mutePrefs = const ChatMutePrefs(),
    this.isLoading = false,
    this.hasError = false,
  });

  final List<ChatRoomModel> rooms;
  final List<ChatMemberModel> teamMembers;
  final int totalUnread;
  final ChatMutePrefs mutePrefs;
  final bool isLoading;
  final bool hasError;

  ChatRoomModel? get groupRoom =>
      rooms.where((r) => r.isGroup).firstOrNull;

  List<ChatRoomModel> get directRooms =>
      rooms.where((r) => !r.isGroup).toList();

  int get groupUnread => groupRoom?.unreadCount ?? 0;

  int get directUnread =>
      directRooms.fold<int>(0, (sum, r) => sum + r.unreadCount);

  ChatRoomsState copyWith({
    List<ChatRoomModel>? rooms,
    List<ChatMemberModel>? teamMembers,
    int? totalUnread,
    ChatMutePrefs? mutePrefs,
    bool? isLoading,
    bool? hasError,
  }) {
    return ChatRoomsState(
      rooms: rooms ?? this.rooms,
      teamMembers: teamMembers ?? this.teamMembers,
      totalUnread: totalUnread ?? this.totalUnread,
      mutePrefs: mutePrefs ?? this.mutePrefs,
      isLoading: isLoading ?? this.isLoading,
      hasError: hasError ?? this.hasError,
    );
  }
}

class ChatRoomsNotifier extends StateNotifier<ChatRoomsState> {
  ChatRoomsNotifier(this._ref) : super(const ChatRoomsState()) {
    _hydrateFromCache();
    _ref.listen<AuthState>(authProvider, (_, next) {
      if (next.isAuthenticated) {
        unawaited(refresh(silent: true));
      } else if (next.status == AuthStatus.unauthenticated) {
        state = const ChatRoomsState();
      }
    });
    _ref.listen<ConnectionStatus>(connectionManagerProvider, (prev, next) {
      if (next.isOnline && !(prev?.isOnline ?? false)) {
        unawaited(_flushAndRefresh());
      }
    });
    if (_ref.read(authProvider).isAuthenticated) {
      unawaited(_flushAndRefresh());
    }
  }

  final Ref _ref;

  void _hydrateFromCache() {
    final repo = _ref.read(chatRepositoryProvider);
    final raw = repo.loadCachedRoomsRaw();
    if (raw == null) return;
    final parsed = repo._parseRoomsData(raw);
    state = state.copyWith(
      rooms: parsed.rooms,
      teamMembers: parsed.teamMembers,
      totalUnread: parsed.totalUnread,
      mutePrefs: parsed.mutePrefs,
    );
  }

  Future<void> _flushAndRefresh() async {
    if (!_ref.read(authProvider).isAuthenticated) return;
    if (!_ref.read(connectionManagerProvider).isOnline) return;
    await _ref.read(chatRepositoryProvider).flushOutbox();
    await refresh(silent: true);
  }

  Future<void> refresh({bool silent = false}) async {
    if (!_ref.read(authProvider).isAuthenticated) return;
    if (!_ref.read(connectionManagerProvider).isOnline) return;
    if (!silent && state.rooms.isEmpty) {
      state = state.copyWith(isLoading: true, hasError: false);
    }
    try {
      await _ref.read(chatRepositoryProvider).flushOutbox();
      final res = await _ref.read(chatRepositoryProvider).fetchRooms();
      state = state.copyWith(
        rooms: res.rooms,
        teamMembers: res.teamMembers,
        totalUnread: res.totalUnread,
        mutePrefs: res.mutePrefs,
        isLoading: false,
        hasError: false,
      );
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        hasError: state.rooms.isEmpty,
      );
    }
  }

  Future<ChatRoomModel?> startDirect(int userId) async {
    // Return already-open local room immediately if present (works even offline!)
    final existing = state.directRooms
        .where((r) => r.otherUser?.id == userId)
        .firstOrNull;
    if (!_ref.read(connectionManagerProvider).isOnline) {
      return existing;
    }
    try {
      final room =
          await _ref.read(chatRepositoryProvider).startDirectChat(userId);
      await refresh(silent: true);
      return room;
    } catch (_) {
      return existing;
    }
  }

  Future<bool> toggleRoomMute(int roomId, bool isMuted) async {
    state = state.copyWith(
      rooms: state.rooms
          .map((r) => r.id == roomId ? r.copyWith(isMuted: isMuted) : r)
          .toList(),
    );
    try {
      final confirmed = await _ref
          .read(chatRepositoryProvider)
          .toggleRoomMute(roomId, isMuted);
      state = state.copyWith(
        rooms: state.rooms
            .map((r) => r.id == roomId ? r.copyWith(isMuted: confirmed) : r)
            .toList(),
      );
      return confirmed;
    } catch (_) {
      await refresh(silent: true);
      return !isMuted;
    }
  }

  Future<void> updateMutePref(String key, bool value) async {
    final prev = state.mutePrefs;
    final optimistic = switch (key) {
      'mute_all_chat' => prev.copyWith(muteAllChat: value),
      'mute_group_chat' => prev.copyWith(muteGroupChat: value),
      'mute_direct_chat' => prev.copyWith(muteDirectChat: value),
      'mute_system_alerts' => prev.copyWith(muteSystemAlerts: value),
      _ => prev,
    };
    state = state.copyWith(mutePrefs: optimistic);
    try {
      final updated = await _ref
          .read(chatRepositoryProvider)
          .updateMutePrefs({key: value});
      state = state.copyWith(mutePrefs: updated);
    } catch (_) {
      state = state.copyWith(mutePrefs: prev);
    }
  }

  void clearRoomUnreadLocally(int roomId) {
    final nextRooms = state.rooms
        .map((r) => r.id == roomId ? r.copyWith(unreadCount: 0) : r)
        .toList();
    final nextTotal = nextRooms.fold<int>(0, (sum, r) => sum + r.unreadCount);
    state = state.copyWith(rooms: nextRooms, totalUnread: nextTotal);
  }
}

final chatRoomsStateProvider =
    StateNotifierProvider<ChatRoomsNotifier, ChatRoomsState>((ref) {
  return ChatRoomsNotifier(ref);
});

final chatTotalUnreadProvider = Provider<int>((ref) {
  return ref.watch(chatRoomsStateProvider.select((s) => s.totalUnread));
});

final chatReferenceOptionsProvider =
    FutureProvider.autoDispose<ChatReferenceOptions>((ref) async {
  return ref.read(chatRepositoryProvider).fetchReferenceOptions();
});
