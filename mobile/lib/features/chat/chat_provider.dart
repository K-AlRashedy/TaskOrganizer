import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/connection_manager.dart';
import '../../core/network/api_client.dart';
import '../auth/auth_provider.dart';
import 'chat_models.dart';

class ChatRepository {
  ChatRepository(this._api);

  final ApiClient _api;

  Future<({
    List<ChatRoomModel> rooms,
    List<ChatMemberModel> teamMembers,
    int totalUnread,
    ChatMutePrefs mutePrefs,
  })> fetchRooms() async {
    final resp = await _api.dio.get<Map<String, dynamic>>('/chat/rooms/');
    final data = resp.data ?? const {};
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

  Future<ChatMessageModel> sendMessage({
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

  Future<ChatMutePrefs> fetchMutePrefs() async {
    final resp = await _api.dio.get<Map<String, dynamic>>(
      '/notifications/preferences/',
    );
    return ChatMutePrefs.fromJson(resp.data ?? const {});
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
  return ChatRepository(ref.read(apiClientProvider));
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
    _ref.listen<AuthState>(authProvider, (_, next) {
      if (next.isAuthenticated) {
        unawaited(refresh(silent: true));
      } else if (next.status == AuthStatus.unauthenticated) {
        state = const ChatRoomsState();
      }
    });
    if (_ref.read(authProvider).isAuthenticated) {
      unawaited(refresh(silent: true));
    }
  }

  final Ref _ref;

  Future<void> refresh({bool silent = false}) async {
    if (!_ref.read(authProvider).isAuthenticated) return;
    if (!_ref.read(connectionManagerProvider).isOnline) return;
    if (!silent && state.rooms.isEmpty) {
      state = state.copyWith(isLoading: true, hasError: false);
    }
    try {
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
    try {
      final room = await _ref.read(chatRepositoryProvider).startDirectChat(userId);
      await refresh(silent: true);
      return room;
    } catch (_) {
      return null;
    }
  }

  Future<bool> toggleRoomMute(int roomId, bool isMuted) async {
    // Optimistic update
    state = state.copyWith(
      rooms: state.rooms
          .map((r) => r.id == roomId ? r.copyWith(isMuted: isMuted) : r)
          .toList(),
    );
    try {
      final confirmed =
          await _ref.read(chatRepositoryProvider).toggleRoomMute(roomId, isMuted);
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
