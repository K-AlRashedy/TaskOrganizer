import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/auth_provider.dart';
import '../../features/chat/chat_provider.dart';
import '../../features/projects/projects_provider.dart';
import '../config/app_preferences.dart';
import '../config/app_router.dart';
import '../config/connection_manager.dart';
import '../network/api_client.dart';
import '../network/token_storage.dart';

class AppNotificationItem {
  const AppNotificationItem({
    required this.id,
    required this.eventType,
    required this.actorName,
    required this.projectId,
    required this.projectCode,
    this.chatRoomId,
    required this.titleAr,
    required this.titleEn,
    required this.bodyAr,
    required this.bodyEn,
    required this.linkUrl,
    required this.isRead,
    required this.createdAt,
  });

  final int id;
  final String eventType;
  final String actorName;
  final int? projectId;
  final String projectCode;
  final int? chatRoomId;
  final String titleAr;
  final String titleEn;
  final String bodyAr;
  final String bodyEn;
  final String linkUrl;
  final bool isRead;
  final String createdAt;

  String localizedTitle(bool isArabic) =>
      isArabic ? (titleAr.isNotEmpty ? titleAr : titleEn) : (titleEn.isNotEmpty ? titleEn : titleAr);

  String localizedBody(bool isArabic) =>
      isArabic ? (bodyAr.isNotEmpty ? bodyAr : bodyEn) : (bodyEn.isNotEmpty ? bodyEn : bodyAr);

  String get flutterRoute {
    if (chatRoomId != null && chatRoomId! > 0) return '/chat/$chatRoomId';
    final docMatch = RegExp(
      r'^/projects/(\d+)/documents/(\d+)/',
    ).firstMatch(linkUrl);
    if (docMatch != null) {
      return '/projects/${docMatch.group(1)}/documents/${docMatch.group(2)}';
    }
    if (projectId != null && projectId! > 0) return '/projects/$projectId';
    if (linkUrl.startsWith('/chat')) return '/chat';
    if (linkUrl.startsWith('/attendance')) return '/attendance';
    if (linkUrl.startsWith('/projects')) return '/projects';
    return '/';
  }

  AppNotificationItem copyWith({bool? isRead}) => AppNotificationItem(
        id: id,
        eventType: eventType,
        actorName: actorName,
        projectId: projectId,
        projectCode: projectCode,
        chatRoomId: chatRoomId,
        titleAr: titleAr,
        titleEn: titleEn,
        bodyAr: bodyAr,
        bodyEn: bodyEn,
        linkUrl: linkUrl,
        isRead: isRead ?? this.isRead,
        createdAt: createdAt,
      );

  factory AppNotificationItem.fromJson(Map<String, dynamic> json) {
    return AppNotificationItem(
      id: (json['id'] as num?)?.toInt() ?? 0,
      eventType: json['event_type']?.toString() ?? 'SYSTEM',
      actorName: json['actor_name']?.toString() ?? '',
      projectId: (json['project_id'] as num?)?.toInt(),
      projectCode: json['project_code']?.toString() ?? '',
      chatRoomId: (json['chat_room_id'] as num?)?.toInt(),
      titleAr: json['title_ar']?.toString() ?? '',
      titleEn: json['title_en']?.toString() ?? '',
      bodyAr: json['body_ar']?.toString() ?? '',
      bodyEn: json['body_en']?.toString() ?? '',
      linkUrl: json['link_url']?.toString() ?? '/dashboard/',
      isRead: json['is_read'] == true,
      createdAt: json['created_at']?.toString() ?? '',
    );
  }
}

class NotificationCenterState {
  const NotificationCenterState({
    this.items = const [],
    this.unreadCount = 0,
    this.latestId = 0,
    this.isLoading = false,
  });

  final List<AppNotificationItem> items;
  final int unreadCount;
  final int latestId;
  final bool isLoading;

  NotificationCenterState copyWith({
    List<AppNotificationItem>? items,
    int? unreadCount,
    int? latestId,
    bool? isLoading,
  }) {
    return NotificationCenterState(
      items: items ?? this.items,
      unreadCount: unreadCount ?? this.unreadCount,
      latestId: latestId ?? this.latestId,
      isLoading: isLoading ?? this.isLoading,
    );
  }
}

/// Manages real-time cross-device notifications:
/// - Synchronizes active LAN/Remote URLs + JWT access token to the Android
///   native [NotificationPollService] so logged-in devices receive OS heads-up
///   notifications even when minimized.
/// - Polls `/api/v1/notifications/` every 10s while active in foreground,
///   updating the live Notification Bell badge and refreshing Dashboard/Projects.
class NotificationCenterNotifier extends StateNotifier<NotificationCenterState> {
  NotificationCenterNotifier(this._ref) : super(const NotificationCenterState()) {
    _initNativeChannel();
    _ref.read(apiClientProvider).setTokenRefreshedCallback(() {
      unawaited(notifyTokenRefreshed());
    });
    _ref.listen<AuthState>(authProvider, (prev, next) {
      if (next.isAuthenticated) {
        unawaited(_onAuthenticated());
      } else if (next.status == AuthStatus.unauthenticated) {
        unawaited(_onLoggedOut());
      }
    });
    _ref.listen<ConnectionStatus>(connectionManagerProvider, (_, __) {
      if (_ref.read(authProvider).isAuthenticated) {
        unawaited(_syncNativeConfig());
      }
    });
    _ref.listen<AppPreferencesState>(appPreferencesProvider, (_, __) {
      if (_ref.read(authProvider).isAuthenticated) {
        unawaited(_syncNativeConfig());
      }
    });

    if (_ref.read(authProvider).isAuthenticated) {
      unawaited(_onAuthenticated());
    }
  }

  static const _channel = MethodChannel('com.factory.projmgmt/notifications');

  final Ref _ref;
  Timer? _pollTimer;
  int _lastNotifiedId = 0;
  bool _pollingNow = false;

  bool get _isAndroid => !kIsWeb && Platform.isAndroid;

  void _initNativeChannel() {
    if (!_isAndroid) return;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onNotificationTap') {
        final route = call.arguments?.toString();
        if (route != null && route.isNotEmpty) {
          _navigateToRoute(route);
        }
      }
    });
  }

  void _navigateToRoute(String route) {
    try {
      final router = _ref.read(appRouterProvider);
      if (route.startsWith('/projects/') || route.startsWith('/chat/')) {
        router.push(route);
      } else {
        router.go(route);
      }
    } catch (_) {}
  }

  Future<void> _onAuthenticated() async {
    await _syncNativeConfig();
    await fetchLatestList();
    _startForegroundTimer();
    await _consumePendingLaunchRoute();
  }

  Future<void> _onLoggedOut() async {
    _pollTimer?.cancel();
    _pollTimer = null;
    _lastNotifiedId = 0;
    state = const NotificationCenterState();
    if (_isAndroid) {
      try {
        await _channel.invokeMethod('stopAndClear');
      } catch (_) {}
    }
  }

  Future<void> _consumePendingLaunchRoute() async {
    if (!_isAndroid) return;
    try {
      final route = await _channel.invokeMethod<String>('consumePendingRoute');
      if (route != null && route.isNotEmpty && route != '/') {
        _navigateToRoute(route);
      }
    } catch (_) {}
  }

  Future<void> _syncNativeConfig() async {
    if (!_isAndroid) return;
    final auth = _ref.read(authProvider);
    if (!auth.isAuthenticated) return;
    try {
      final token = await _ref.read(tokenStorageProvider).getAccessToken() ?? '';
      if (token.isEmpty) return;
      final conn = _ref.read(connectionManagerProvider);
      final prefs = _ref.read(appPreferencesProvider);
      final nativeLast =
          await _channel.invokeMethod<int>('getLastNotifiedId') ?? 0;
      if (nativeLast > _lastNotifiedId) {
        _lastNotifiedId = nativeLast;
      }
      await _channel.invokeMethod('configureAndStart', {
        'accessToken': token,
        'lanUrl': conn.lanUrl,
        'remoteUrl': conn.remoteUrl,
        'activeUrl': conn.effectiveBaseUrl,
        'lang': prefs.locale.languageCode,
        'lastNotifiedId': _lastNotifiedId > 0 ? _lastNotifiedId : null,
      });
    } catch (_) {}
  }

  void _startForegroundTimer() {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(
      const Duration(seconds: 10),
      (_) => unawaited(pollForNew()),
    );
  }

  /// Called on startup or when opening the Notification Bell drawer.
  Future<void> fetchLatestList() async {
    final auth = _ref.read(authProvider);
    final conn = _ref.read(connectionManagerProvider);
    if (!auth.isAuthenticated || !conn.isOnline) return;

    state = state.copyWith(isLoading: state.items.isEmpty);
    try {
      final resp = await _ref
          .read(apiClientProvider)
          .dio
          .get<Map<String, dynamic>>(
            '/notifications/',
            queryParameters: const {'limit': 30},
          );
      final data = resp.data ?? const {};
      final latestId = (data['latest_id'] as num?)?.toInt() ?? 0;
      final unread = (data['unread_count'] as num?)?.toInt() ?? 0;
      final rawList = (data['results'] as List<dynamic>?) ?? const [];
      final parsed = rawList
          .whereType<Map<String, dynamic>>()
          .map(AppNotificationItem.fromJson)
          .toList();

      if (_lastNotifiedId == 0 && latestId > 0) {
        _lastNotifiedId = latestId;
        if (_isAndroid) {
          try {
            await _channel.invokeMethod('setLastNotifiedId', {'id': latestId});
          } catch (_) {}
        }
      }

      state = state.copyWith(
        items: parsed,
        unreadCount: unread,
        latestId: latestId > state.latestId ? latestId : state.latestId,
        isLoading: false,
      );
    } catch (_) {
      state = state.copyWith(isLoading: false);
    }
  }

  /// Periodic foreground poll checking for newly arrived events since `_lastNotifiedId`.
  Future<void> pollForNew() async {
    if (_pollingNow) return;
    final auth = _ref.read(authProvider);
    final conn = _ref.read(connectionManagerProvider);
    if (!auth.isAuthenticated || !conn.isOnline) return;

    _pollingNow = true;
    try {
      // Sync lastNotifiedId with native background service first to prevent duplicates
      if (_isAndroid) {
        try {
          final nativeLast =
              await _channel.invokeMethod<int>('getLastNotifiedId') ?? 0;
          if (nativeLast > _lastNotifiedId) {
            _lastNotifiedId = nativeLast;
          }
        } catch (_) {}
      }

      final since = _lastNotifiedId;
      final resp = await _ref
          .read(apiClientProvider)
          .dio
          .get<Map<String, dynamic>>(
            '/notifications/',
            queryParameters: {
              if (since > 0) 'since_id': since,
              'limit': 20,
            },
          );
      final data = resp.data ?? const {};
      final latestId = (data['latest_id'] as num?)?.toInt() ?? 0;
      final unread = (data['unread_count'] as num?)?.toInt() ?? 0;
      final rawList = (data['results'] as List<dynamic>?) ?? const [];
      final fresh = rawList
          .whereType<Map<String, dynamic>>()
          .map(AppNotificationItem.fromJson)
          .toList();

      if (since == 0) {
        if (latestId > 0) {
          _lastNotifiedId = latestId;
          if (_isAndroid) {
            try {
              await _channel.invokeMethod('setLastNotifiedId', {'id': latestId});
            } catch (_) {}
          }
        }
        state = state.copyWith(
          items: fresh,
          unreadCount: unread,
          latestId: latestId,
        );
        return;
      }

      if (fresh.isEmpty) {
        if (unread != state.unreadCount) {
          state = state.copyWith(unreadCount: unread);
        }
        return;
      }

      final isArabic = _ref.read(appPreferencesProvider).isArabic;
      final merged = [...state.items];
      int maxId = _lastNotifiedId;

      for (final n in fresh) {
        if (n.id > maxId) maxId = n.id;
        if (!merged.any((x) => x.id == n.id)) {
          merged.insert(0, n);
        }
        if (n.id > _lastNotifiedId && _isAndroid) {
          try {
            await _channel.invokeMethod('showLocalNotification', {
              'id': n.id,
              'title': n.localizedTitle(isArabic),
              'body': n.localizedBody(isArabic),
              'route': n.flutterRoute,
            });
          } catch (_) {}
        }
      }

      _lastNotifiedId = maxId;
      state = state.copyWith(
        items: merged.take(35).toList(),
        unreadCount: unread,
        latestId: latestId > state.latestId ? latestId : state.latestId,
      );

      // Keep active dashboards/lists/chat unread badges fresh when remote updates arrive
      _ref.invalidate(dashboardSummaryProvider);
      _ref.invalidate(projectsListProvider);
      unawaited(_ref.read(chatRoomsStateProvider.notifier).refresh(silent: true));
    } catch (_) {
      // Transient offline / timeout ignored cleanly
    } finally {
      _pollingNow = false;
    }
  }

  Future<void> markAllRead() async {
    final auth = _ref.read(authProvider);
    if (!auth.isAuthenticated) return;
    final targetId = state.latestId;
    state = state.copyWith(
      unreadCount: 0,
      items: state.items.map((e) => e.copyWith(isRead: true)).toList(),
    );
    try {
      await _ref.read(apiClientProvider).dio.post<Map<String, dynamic>>(
        '/notifications/mark-read/',
        data: {if (targetId > 0) 'last_read_id': targetId},
      );
    } catch (_) {}
  }

  /// Sync refreshed token down to native Android service.
  Future<void> notifyTokenRefreshed() => _syncNativeConfig();

  Future<void> onAppResumed() async {
    if (!_ref.read(authProvider).isAuthenticated) return;
    await _syncNativeConfig();
    await pollForNew();
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }
}

final notificationCenterProvider =
    StateNotifierProvider<NotificationCenterNotifier, NotificationCenterState>(
  (ref) => NotificationCenterNotifier(ref),
);
