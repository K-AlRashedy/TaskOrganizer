import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../core/config/app_preferences.dart';
import '../../core/config/connection_manager.dart';
import '../../core/network/api_client.dart';
import '../../core/sync/photo_compressor.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/connection_status_pill.dart';
import '../../core/widgets/responsive_layout.dart';
import '../../core/widgets/ui_kit.dart';
import '../auth/auth_provider.dart';
import 'chat_models.dart';
import 'chat_provider.dart';

/// Opens the reusable WhatsApp-style Notification Mute Settings modal sheet.
Future<void> showMuteSettingsSheet(BuildContext context, WidgetRef ref) async {
  ref.read(chatRoomsStateProvider.notifier).refresh(silent: true);
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    constraints: const BoxConstraints(maxWidth: 540),
    builder: (_) => const _MuteSettingsSheet(),
  );
}

class _MuteSettingsSheet extends ConsumerWidget {
  const _MuteSettingsSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = ref.watch(appPreferencesProvider).isArabic;
    final prefs = ref.watch(chatRoomsStateProvider).mutePrefs;
    final notifier = ref.read(chatRoomsStateProvider.notifier);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final mutedColor = AppColors.textSecondary(isDark);

    Widget tile({
      required IconData icon,
      required Color accent,
      required String title,
      required String subtitle,
      required bool value,
      required ValueChanged<bool> onChanged,
    }) {
      return SwitchListTile(
        value: value,
        onChanged: onChanged,
        activeThumbColor: AppColors.primaryBlue,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
        secondary: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: AppColors.pillPalette(accent, isDark: isDark).bg,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 18, color: accent),
        ),
        title: Text(
          title,
          style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          subtitle,
          style: TextStyle(fontSize: 11.5, color: mutedColor),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 26),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SheetHandle(),
            const SizedBox(height: 16),
            Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: AppColors.pillPalette(
                      AppColors.warning,
                      isDark: isDark,
                    ).bg,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.notifications_off_rounded,
                    size: 19,
                    color: AppColors.warning,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isArabic
                            ? 'إعدادات كتم الإشعارات (Mute)'
                            : 'Notification Mute Settings',
                        style: const TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        isArabic
                            ? 'تحكم في الرسائل والإشعارات التي تريد كتمها'
                            : 'Choose which chats or system alerts to silence',
                        style: TextStyle(fontSize: 12, color: mutedColor),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  tile(
                    icon: Icons.chat_bubble_outline_rounded,
                    accent: AppColors.danger,
                    title: isArabic
                        ? 'كتم جميع إشعارات الشات'
                        : 'Mute all chat notifications',
                    subtitle: isArabic
                        ? 'إيقاف كل تنبيهات الجروب والرسائل الخاصة'
                        : 'Silence both team group & private direct messages',
                    value: prefs.muteAllChat,
                    onChanged: (v) =>
                        notifier.updateMutePref('mute_all_chat', v),
                  ),
                  Divider(height: 1, color: AppColors.border(isDark)),
                  tile(
                    icon: Icons.groups_rounded,
                    accent: AppColors.primaryBlue,
                    title: isArabic
                        ? 'كتم إشعارات جروب الفريق'
                        : 'Mute team group chat',
                    subtitle: isArabic
                        ? 'عدم إرسال تنبيهات لرسائل المجموعة العامة'
                        : 'Silence alerts from the shared team group',
                    value: prefs.muteGroupChat,
                    onChanged: (v) =>
                        notifier.updateMutePref('mute_group_chat', v),
                  ),
                  Divider(height: 1, color: AppColors.border(isDark)),
                  tile(
                    icon: Icons.person_outline_rounded,
                    accent: AppColors.indigo,
                    title: isArabic
                        ? 'كتم إشعارات الرسائل الخاصة'
                        : 'Mute private DMs',
                    subtitle: isArabic
                        ? 'عدم إرسال تنبيهات للمحادثات الفردية'
                        : 'Silence alerts from 1-on-1 private chats',
                    value: prefs.muteDirectChat,
                    onChanged: (v) =>
                        notifier.updateMutePref('mute_direct_chat', v),
                  ),
                  Divider(height: 1, color: AppColors.border(isDark)),
                  tile(
                    icon: Icons.engineering_rounded,
                    accent: AppColors.warning,
                    title: isArabic
                        ? 'كتم إشعارات المشاريع والنظام'
                        : 'Mute project & system alerts',
                    subtitle: isArabic
                        ? 'كتم تنبيهات المهام والتحديثات وكشف الحضور'
                        : 'Silence project, task, site update & attendance alerts',
                    value: prefs.muteSystemAlerts,
                    onChanged: (v) =>
                        notifier.updateMutePref('mute_system_alerts', v),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Main Chat Hub (`/chat`):
/// - Automatically enters the **Team Group Chat** immediately!
/// - On Mobile (`< 860dp`): Sleek top switcher between **جروب الفريق (default active)**
///   and **محادثات خاصة** (with 1-tap Team Members avatar rail to DM any colleague, even offline!).
/// - On Tablet / Wide (`>= 860dp`): WhatsApp 2-Pane Split Layout with Team Group Chat open
///   by default + Quick Team Members DM rail inside the sidebar.
class ChatHubScreen extends ConsumerStatefulWidget {
  const ChatHubScreen({super.key, this.initialRoomId});

  final int? initialRoomId;

  @override
  ConsumerState<ChatHubScreen> createState() => _ChatHubScreenState();
}

class _ChatHubScreenState extends ConsumerState<ChatHubScreen> {
  final _searchCtrl = TextEditingController();
  int? _selectedRoomId;
  int _mobileMode = 0; // 0 = Auto Team Group Chat, 1 = Private DMs & Team Directory
  Timer? _roomsTimer;

  @override
  void initState() {
    super.initState();
    _selectedRoomId = widget.initialRoomId;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(chatRoomsStateProvider.notifier).refresh();
    });
    _roomsTimer = Timer.periodic(
      const Duration(seconds: 6),
      (_) => ref.read(chatRoomsStateProvider.notifier).refresh(silent: true),
    );
  }

  @override
  void dispose() {
    _roomsTimer?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _openDirectWithMember(ChatMemberModel member) async {
    final isArabic = ref.read(appPreferencesProvider).isArabic;
    final room =
        await ref.read(chatRoomsStateProvider.notifier).startDirect(member.id);
    if (!mounted) return;
    if (room == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isArabic
                ? 'تعذر فتح المحادثة الآن — تأكد من تحديث السيرفر والاتصال'
                : 'Could not open private chat — check connection',
          ),
        ),
      );
      return;
    }

    if (AppBreakpoints.useTwoColumnContent(context)) {
      setState(() => _selectedRoomId = room.id);
    } else {
      await context.push('/chat/${room.id}');
      ref.read(chatRoomsStateProvider.notifier).refresh(silent: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = ref.watch(appPreferencesProvider).isArabic;
    final roomsState = ref.watch(chatRoomsStateProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = AppColors.textSecondary(isDark);
    final isTabletOrWider = AppBreakpoints.isTabletOrWider(context);
    final isSplitChat = AppBreakpoints.useTwoColumnContent(context);

    final groupRoom = roomsState.groupRoom;
    final directRooms = roomsState.directRooms;
    final members = roomsState.teamMembers;

    // Auto-select pinned Team Group on wide split-pane
    int? activeId = _selectedRoomId;
    if (isSplitChat && activeId == null && groupRoom != null) {
      activeId = groupRoom.id;
    } else if (isSplitChat && activeId == null && roomsState.rooms.isNotEmpty) {
      activeId = roomsState.rooms.first.id;
    }

    final q = _searchCtrl.text.trim().toLowerCase();
    final filteredAllRooms = roomsState.rooms.where((r) {
      if (q.isEmpty) return true;
      return r.titleAr.toLowerCase().contains(q) ||
          r.titleEn.toLowerCase().contains(q) ||
          r.lastMessagePreview.toLowerCase().contains(q);
    }).toList();

    final filteredDirectRooms = directRooms.where((r) {
      if (q.isEmpty) return true;
      return r.titleAr.toLowerCase().contains(q) ||
          r.titleEn.toLowerCase().contains(q) ||
          r.lastMessagePreview.toLowerCase().contains(q);
    }).toList();

    Widget buildQuickMembersStrip() {
      if (members.isEmpty) return const SizedBox.shrink();
      return Container(
        color: AppColors.surface(isDark),
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isArabic
                  ? 'راسل أي عضو من الفريق (حتى لو أوفلاين)'
                  : 'Direct message any teammate (even offline)',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: muted,
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 76,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: members.length,
                separatorBuilder: (_, __) => const SizedBox(width: 12),
                itemBuilder: (context, idx) {
                  final m = members[idx];
                  final existingDm = directRooms
                      .where((r) => r.otherUser?.id == m.id)
                      .firstOrNull;
                  final dmUnread = existingDm?.unreadCount ?? 0;

                  return InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => _openDirectWithMember(m),
                    child: SizedBox(
                      width: 66,
                      child: Column(
                        children: [
                          Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(2.5),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: dmUnread > 0
                                        ? AppColors.success
                                        : AppColors.primaryBlue
                                            .withValues(alpha: 0.35),
                                    width: 2,
                                  ),
                                ),
                                child: AvatarCircle(
                                  name: m.displayName,
                                  size: 44,
                                  solid: true,
                                ),
                              ),
                              if (dmUnread > 0)
                                PositionedDirectional(
                                  top: -2,
                                  end: -2,
                                  child: Container(
                                    constraints: const BoxConstraints(
                                      minWidth: 18,
                                      minHeight: 18,
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.success,
                                      borderRadius: BorderRadius.circular(999),
                                      border: Border.all(
                                        color: AppColors.surface(isDark),
                                        width: 1.5,
                                      ),
                                    ),
                                    alignment: Alignment.center,
                                    child: Text(
                                      '$dmUnread',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 5),
                          Text(
                            m.displayName.split(' ').first,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary(isDark),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      );
    }

    Widget buildErrorOrSyncPlaceholder() {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: EmptyStateView(
              icon: Icons.chat_bubble_outline_rounded,
              title: isArabic
                  ? 'جاري الاتصال بغرفة المحادثات...'
                  : 'Connecting to Team Chat...',
              subtitle: isArabic
                  ? 'تأكد من الاتصال بالسيرفر وتحديثه لآخر نسخة لتفعيل الجروب والرسائل الخاصة.'
                  : 'Make sure the server is reachable and migrated to the latest version.',
              actionLabel: isArabic ? 'إعادة المحاولة' : 'Retry',
              onAction: () =>
                  ref.read(chatRoomsStateProvider.notifier).refresh(),
            ),
          ),
        ),
      );
    }

    // WIDE TABLET / DESKTOP LAYOUT (>= 860dp): WhatsApp Split-Pane
    if (isSplitChat) {
      return Scaffold(
        appBar: AppBar(
          title: Text(isArabic ? 'المحادثات' : 'Team Chat'),
          actions: [ConnectionStatusPill(showAvatar: !isTabletOrWider)],
        ),
        body: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: 348,
              child: Column(
                children: [
                  Container(
                    color: AppColors.surface(isDark),
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _searchCtrl,
                            onChanged: (_) => setState(() {}),
                            decoration: InputDecoration(
                              hintText: isArabic
                                  ? 'ابحث في المحادثات...'
                                  : 'Search chats...',
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              prefixIcon:
                                  const Icon(Icons.search_rounded, size: 19),
                              suffixIcon: _searchCtrl.text.isNotEmpty
                                  ? IconButton(
                                      icon: const Icon(Icons.close_rounded,
                                          size: 17),
                                      onPressed: () {
                                        _searchCtrl.clear();
                                        setState(() {});
                                      },
                                    )
                                  : null,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          tooltip: isArabic ? 'كتم الإشعارات' : 'Mute settings',
                          onPressed: () => showMuteSettingsSheet(context, ref),
                          style: IconButton.styleFrom(
                            backgroundColor: AppColors.subtle(isDark),
                            foregroundColor: AppColors.textSecondary(isDark),
                          ),
                          icon: const Icon(
                            Icons.notifications_off_outlined,
                            size: 19,
                          ),
                        ),
                      ],
                    ),
                  ),
                  buildQuickMembersStrip(),
                  Divider(height: 1, color: AppColors.border(isDark)),
                  Expanded(
                    child: roomsState.isLoading && roomsState.rooms.isEmpty
                        ? const Center(child: CircularProgressIndicator())
                        : roomsState.rooms.isEmpty
                            ? buildErrorOrSyncPlaceholder()
                            : RefreshIndicator(
                                color: AppColors.primaryBlue,
                                onRefresh: () => ref
                                    .read(chatRoomsStateProvider.notifier)
                                    .refresh(),
                                child: ListView.separated(
                                  padding:
                                      const EdgeInsets.fromLTRB(12, 10, 12, 24),
                                  itemCount: filteredAllRooms.length,
                                  separatorBuilder: (_, __) =>
                                      const SizedBox(height: 8),
                                  itemBuilder: (context, idx) {
                                    final r = filteredAllRooms[idx];
                                    return _ChatRoomTile(
                                      room: r,
                                      selected: activeId == r.id,
                                      isArabic: isArabic,
                                      onTap: () =>
                                          setState(() => _selectedRoomId = r.id),
                                    );
                                  },
                                ),
                              ),
                  ),
                ],
              ),
            ),
            VerticalDivider(width: 1, color: AppColors.border(isDark)),
            Expanded(
              child: activeId != null
                  ? ChatThreadPane(
                      key: ValueKey('pane-room-$activeId'),
                      roomId: activeId,
                      showHeaderBar: true,
                    )
                  : buildErrorOrSyncPlaceholder(),
            ),
          ],
        ),
      );
    }

    // MOBILE LAYOUT (< 860dp): Auto-enters Team Group Chat immediately with a crisp
    // top segmented switcher to jump to Private DMs & Team Directory in 1 tap!
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppColors.primaryBlue, Color(0xFF06B6D4)],
                ),
                borderRadius: BorderRadius.circular(10),
              ),
              alignment: Alignment.center,
              child: Icon(
                _mobileMode == 0
                    ? Icons.groups_rounded
                    : Icons.lock_outline_rounded,
                color: Colors.white,
                size: 18,
              ),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                _mobileMode == 0
                    ? (isArabic ? 'جروب الفريق' : 'Team Group')
                    : (isArabic ? 'محادثات خاصة' : 'Private Chats'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
        actions: [
          if (_mobileMode == 0 && groupRoom != null)
            IconButton(
              tooltip: groupRoom.isMuted
                  ? (isArabic ? 'إلغاء كتم الجروب' : 'Unmute group')
                  : (isArabic ? 'كتم الجروب' : 'Mute group'),
              onPressed: () => ref
                  .read(chatRoomsStateProvider.notifier)
                  .toggleRoomMute(groupRoom.id, !groupRoom.isMuted),
              icon: Icon(
                groupRoom.isMuted
                    ? Icons.volume_off_rounded
                    : Icons.notifications_outlined,
                size: 20,
                color: groupRoom.isMuted ? AppColors.warning : null,
              ),
            ),
          IconButton(
            tooltip: isArabic ? 'إعدادات كتم الصوت' : 'Mute settings',
            onPressed: () => showMuteSettingsSheet(context, ref),
            icon: const Icon(Icons.tune_rounded, size: 20),
          ),
          ConnectionStatusPill(showAvatar: !isTabletOrWider),
        ],
      ),
      body: Column(
        children: [
          // Clean WhatsApp Mode Switcher: [ Team Group (Default) | Private DMs ]
          Container(
            color: AppColors.surface(isDark),
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: AppColors.subtle(isDark),
                borderRadius: BorderRadius.circular(13),
                border: Border.all(color: AppColors.border(isDark)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _ModeTabPill(
                      icon: Icons.groups_rounded,
                      label: isArabic ? 'جروب الفريق' : 'Team Group',
                      badgeCount: roomsState.groupUnread,
                      active: _mobileMode == 0,
                      onTap: () => setState(() => _mobileMode = 0),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: _ModeTabPill(
                      icon: Icons.person_rounded,
                      label: isArabic ? 'رسائل خاصة' : 'Private DMs',
                      badgeCount: roomsState.directUnread,
                      active: _mobileMode == 1,
                      onTap: () => setState(() => _mobileMode = 1),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Divider(height: 1, color: AppColors.border(isDark)),

          // Active Mode Body
          Expanded(
            child: _mobileMode == 0
                ? (groupRoom != null
                    ? ChatThreadPane(
                        key: ValueKey('mobile-group-${groupRoom.id}'),
                        roomId: groupRoom.id,
                        showHeaderBar: false,
                      )
                    : (roomsState.isLoading
                        ? const Center(child: CircularProgressIndicator())
                        : buildErrorOrSyncPlaceholder()))
                : Column(
                    children: [
                      buildQuickMembersStrip(),
                      Divider(height: 1, color: AppColors.border(isDark)),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
                        child: TextField(
                          controller: _searchCtrl,
                          onChanged: (_) => setState(() {}),
                          decoration: InputDecoration(
                            hintText: isArabic
                                ? 'ابحث في المحادثات الخاصة...'
                                : 'Search private chats...',
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            prefixIcon:
                                const Icon(Icons.search_rounded, size: 19),
                          ),
                        ),
                      ),
                      Expanded(
                        child: filteredDirectRooms.isEmpty
                            ? Center(
                                child: Padding(
                                  padding: const EdgeInsets.all(24),
                                  child: EmptyStateView(
                                    icon: Icons.mark_chat_unread_outlined,
                                    title: isArabic
                                        ? 'لا توجد محادثات خاصة بعد'
                                        : 'No private chats yet',
                                    subtitle: isArabic
                                        ? 'اضغط على أي زميل من الأعلى لبدء محادثة خاصة فوراً حتى لو كان أوفلاين.'
                                        : 'Tap any teammate above to start a private message anytime, even if they are offline.',
                                  ),
                                ),
                              )
                            : RefreshIndicator(
                                color: AppColors.primaryBlue,
                                onRefresh: () => ref
                                    .read(chatRoomsStateProvider.notifier)
                                    .refresh(),
                                child: ListView.separated(
                                  padding:
                                      const EdgeInsets.fromLTRB(14, 8, 14, 24),
                                  itemCount: filteredDirectRooms.length,
                                  separatorBuilder: (_, __) =>
                                      const SizedBox(height: 8),
                                  itemBuilder: (context, idx) {
                                    final r = filteredDirectRooms[idx];
                                    return _ChatRoomTile(
                                      room: r,
                                      selected: false,
                                      isArabic: isArabic,
                                      onTap: () async {
                                        await context.push('/chat/${r.id}');
                                        ref
                                            .read(
                                                chatRoomsStateProvider.notifier)
                                            .refresh(silent: true);
                                      },
                                    );
                                  },
                                ),
                              ),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _ModeTabPill extends StatelessWidget {
  const _ModeTabPill({
    required this.icon,
    required this.label,
    required this.badgeCount,
    required this.active,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final int badgeCount;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: active ? AppColors.primaryBlue : Colors.transparent,
      borderRadius: BorderRadius.circular(10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 16,
                color: active ? Colors.white : AppColors.textSecondary(isDark),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color:
                        active ? Colors.white : AppColors.textSecondary(isDark),
                  ),
                ),
              ),
              if (badgeCount > 0) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 1.5,
                  ),
                  decoration: BoxDecoration(
                    color: active ? Colors.white : AppColors.success,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    badgeCount > 99 ? '99+' : '$badgeCount',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: active ? AppColors.primaryBlue : Colors.white,
                      fontFeatures: AppTheme.tabularNums,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ChatRoomTile extends StatelessWidget {
  const _ChatRoomTile({
    required this.room,
    required this.selected,
    required this.isArabic,
    required this.onTap,
  });

  final ChatRoomModel room;
  final bool selected;
  final bool isArabic;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = AppColors.textSecondary(isDark);
    final dt = DateTime.tryParse(room.lastMessageAt)?.toLocal();
    final timeStr = dt != null ? DateFormat('HH:mm').format(dt) : '';

    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      backgroundColor: selected
          ? AppColors.pillPalette(AppColors.primaryBlue, isDark: isDark).bg
          : AppColors.surface(isDark),
      borderColor: selected ? AppColors.primaryBlue : AppColors.border(isDark),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: room.isGroup
                    ? const [AppColors.primaryBlue, Color(0xFF06B6D4)]
                    : const [Color(0xFF1E293B), Color(0xFF334155)],
              ),
              borderRadius: BorderRadius.circular(14),
            ),
            alignment: Alignment.center,
            child: room.isGroup
                ? const Icon(Icons.groups_rounded,
                    color: Colors.white, size: 22)
                : Text(
                    _initials(room.localizedTitle(isArabic)),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                    ),
                  ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        room.localizedTitle(isArabic),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      timeStr,
                      style: TextStyle(
                        fontSize: 11,
                        color: room.unreadCount > 0 ? AppColors.success : muted,
                        fontWeight: room.unreadCount > 0
                            ? FontWeight.w800
                            : FontWeight.w500,
                        fontFeatures: AppTheme.tabularNums,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        room.lastMessagePreview.isNotEmpty
                            ? (room.isGroup && room.lastMessageSender.isNotEmpty
                                ? '${room.lastMessageSender}: ${room.lastMessagePreview}'
                                : room.lastMessagePreview)
                            : (isArabic
                                ? 'ابدأ المحادثة الآن...'
                                : 'Start chatting...'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12.5, color: muted),
                      ),
                    ),
                    if (room.isMuted) ...[
                      const SizedBox(width: 6),
                      Icon(Icons.volume_off_rounded, size: 15, color: muted),
                    ],
                    if (room.unreadCount > 0) ...[
                      const SizedBox(width: 6),
                      Container(
                        constraints: const BoxConstraints(
                          minWidth: 20,
                          minHeight: 20,
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        decoration: BoxDecoration(
                          color: AppColors.success,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          room.unreadCount > 99 ? '99+' : '${room.unreadCount}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            fontFeatures: AppTheme.tabularNums,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Full-screen phone chat thread (`/chat/:roomId`), also target of notification deep-links.
class ChatThreadScreen extends ConsumerWidget {
  const ChatThreadScreen({super.key, required this.roomId});

  final int roomId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = ref.watch(appPreferencesProvider).isArabic;
    final room = ref
        .watch(chatRoomsStateProvider)
        .rooms
        .where((r) => r.id == roomId)
        .firstOrNull;
    final title =
        room?.localizedTitle(isArabic) ?? (isArabic ? 'المحادثة' : 'Chat');

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: (room?.isGroup ?? false)
                    ? AppColors.primaryBlue
                    : const Color(0xFF1E293B),
                borderRadius: BorderRadius.circular(11),
              ),
              alignment: Alignment.center,
              child: (room?.isGroup ?? false)
                  ? const Icon(Icons.groups_rounded,
                      color: Colors.white, size: 18)
                  : Text(
                      _initials(title),
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                      ),
                    ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
        actions: [
          if (room != null)
            IconButton(
              tooltip: room.isMuted
                  ? (isArabic ? 'إلغاء الكتم' : 'Unmute')
                  : (isArabic ? 'كتم المحادثة' : 'Mute chat'),
              onPressed: () => ref
                  .read(chatRoomsStateProvider.notifier)
                  .toggleRoomMute(room.id, !room.isMuted),
              icon: Icon(
                room.isMuted
                    ? Icons.notifications_off_rounded
                    : Icons.notifications_active_outlined,
                color: room.isMuted ? AppColors.warning : null,
                size: 20,
              ),
            ),
          IconButton(
            tooltip: isArabic ? 'إعدادات كتم الصوت' : 'Mute settings',
            onPressed: () => showMuteSettingsSheet(context, ref),
            icon: const Icon(Icons.tune_rounded, size: 20),
          ),
        ],
      ),
      body: ChatThreadPane(
        roomId: roomId,
        showHeaderBar: false,
      ),
    );
  }
}

/// Reusable WhatsApp-style interactive Chat Thread with live 4s polling,
/// offline local cache + offline outbox queue (send anytime, syncs when online!),
/// `@mention` colleague picker, `#update / project` reference cards, replies & photos.
class ChatThreadPane extends ConsumerStatefulWidget {
  const ChatThreadPane({
    super.key,
    required this.roomId,
    this.showHeaderBar = false,
  });

  final int roomId;
  final bool showHeaderBar;

  @override
  ConsumerState<ChatThreadPane> createState() => _ChatThreadPaneState();
}

class _ChatThreadPaneState extends ConsumerState<ChatThreadPane> {
  static const _uuid = Uuid();
  final _draftCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  final _picker = ImagePicker();

  ChatRoomModel? _room;
  List<ChatMessageModel> _messages = [];
  bool _loading = true;
  bool _sending = false;
  Timer? _pollTimer;

  ChatMessageModel? _replyTo;
  ChatRefProject? _selectedProject;
  ChatRefUpdate? _selectedUpdate;
  String? _stagedImagePath;

  @override
  void initState() {
    super.initState();
    _hydrateCachedThread();
    _loadMessages(full: true);
    _pollTimer = Timer.periodic(
      const Duration(seconds: 4),
      (_) => _loadMessages(full: false),
    );
  }

  void _hydrateCachedThread() {
    final repo = ref.read(chatRepositoryProvider);
    final cached = repo.loadCachedMessages(widget.roomId);
    final pendingForRoom = repo
        .loadOutbox()
        .where((o) => o.roomId == widget.roomId)
        .toList();
    final me = ref.read(authProvider).user;

    final combined = [
      ...cached,
      for (final p in pendingForRoom)
        ChatMessageModel(
          id: -p.localId.hashCode.abs(),
          roomId: widget.roomId,
          senderId: me?.id ?? 0,
          senderUsername: me?.username ?? '',
          senderName: me?.displayName ?? '',
          senderRole: me?.role ?? '',
          body: p.body,
          imageUrl: '',
          createdAt: p.createdAt,
          isPending: true,
        ),
    ];
    if (combined.isNotEmpty) {
      _messages = combined;
      _loading = false;
    }
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _draftCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadMessages({required bool full}) async {
    if (!mounted) return;
    if (!ref.read(connectionManagerProvider).isOnline) {
      if (mounted && _loading) setState(() => _loading = false);
      return;
    }
    try {
      final repo = ref.read(chatRepositoryProvider);
      final flushed = await repo.flushOutbox();

      final syncedMsgs = _messages.where((m) => !m.isPending && m.id > 0).toList();
      final afterId = (!full && flushed == 0 && syncedMsgs.isNotEmpty)
          ? syncedMsgs.last.id
          : 0;

      final res = await repo.fetchMessages(widget.roomId, afterId: afterId);
      if (!mounted) return;

      final shouldScroll = full || flushed > 0 || res.messages.isNotEmpty;
      setState(() {
        _room = res.room;
        if (full || flushed > 0) {
          _messages = res.messages;
        } else {
          final next = _messages.where((m) => !m.isPending).toList();
          for (final m in res.messages) {
            if (!next.any((x) => x.id == m.id)) {
              next.add(m);
            }
          }
          _messages = next;
        }
        _loading = false;
      });
      await repo.saveCachedMessages(
        widget.roomId,
        _messages.where((m) => !m.isPending && m.id > 0).toList(),
      );
      ref
          .read(chatRoomsStateProvider.notifier)
          .clearRoomUnreadLocally(widget.roomId);

      if (shouldScroll) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (_scrollCtrl.hasClients) {
            _scrollCtrl.animateTo(
              _scrollCtrl.position.maxScrollExtent,
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOut,
            );
          }
        });
      }
    } catch (_) {
      if (mounted && _loading) setState(() => _loading = false);
    }
  }

  Future<void> _send() async {
    if (_sending) return;
    final text = _draftCtrl.text.trim();
    if (text.isEmpty &&
        _stagedImagePath == null &&
        _selectedProject == null &&
        _selectedUpdate == null) {
      return;
    }

    final isArabic = ref.read(appPreferencesProvider).isArabic;
    final repo = ref.read(chatRepositoryProvider);
    final me = ref.read(authProvider).user;
    final refProj = _selectedProject;
    final refUpd = _selectedUpdate;
    final reply = _replyTo;
    final imgPath = _stagedImagePath;

    setState(() => _sending = true);
    try {
      final sent = await repo.sendMessageOnline(
        roomId: widget.roomId,
        body: text,
        referencedProjectId: refUpd == null ? refProj?.id : null,
        referencedUpdateId: refUpd?.id,
        replyToId: reply?.id,
        imageFilePath: imgPath,
      );
      if (!mounted) return;
      setState(() {
        if (!_messages.any((x) => x.id == sent.id)) {
          _messages.add(sent);
        }
        _draftCtrl.clear();
        _replyTo = null;
        _selectedProject = null;
        _selectedUpdate = null;
        _stagedImagePath = null;
      });
      await repo.saveCachedMessages(
        widget.roomId,
        _messages.where((m) => !m.isPending && m.id > 0).toList(),
      );
      ref.read(chatRoomsStateProvider.notifier).refresh(silent: true);
    } catch (_) {
      // Offline / transient network error -> queue message locally so it auto-sends once online!
      final nowIso = DateTime.now().toUtc().toIso8601String();
      final localId = _uuid.v4();
      await repo.enqueueOfflineMessage(
        PendingOutboxMessage(
          localId: localId,
          roomId: widget.roomId,
          body: text,
          createdAt: nowIso,
          referencedProjectId: refUpd == null ? refProj?.id : null,
          referencedUpdateId: refUpd?.id,
          replyToId: reply?.id,
          imageFilePath: imgPath,
        ),
      );
      if (!mounted) return;
      setState(() {
        _messages.add(
          ChatMessageModel(
            id: -localId.hashCode.abs(),
            roomId: widget.roomId,
            senderId: me?.id ?? 0,
            senderUsername: me?.username ?? '',
            senderName: me?.displayName ?? '',
            senderRole: me?.role ?? '',
            body: text,
            imageUrl: '',
            referencedProject: refProj,
            referencedUpdate: refUpd,
            replyTo: reply == null
                ? null
                : ChatReplyPreview(
                    id: reply.id,
                    senderName: reply.senderName,
                    body: reply.body,
                  ),
            createdAt: nowIso,
            isPending: true,
          ),
        );
        _draftCtrl.clear();
        _replyTo = null;
        _selectedProject = null;
        _selectedUpdate = null;
        _stagedImagePath = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isArabic
                ? 'تم حفظ الرسالة وستُرسل تلقائياً فور عودة الاتصال'
                : 'Message queued — will send automatically when back online',
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _sending = false);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (_scrollCtrl.hasClients) {
            _scrollCtrl.animateTo(
              _scrollCtrl.position.maxScrollExtent,
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOut,
            );
          }
        });
      }
    }
  }

  Future<void> _pickPhoto() async {
    final xf = await _picker.pickImage(source: ImageSource.gallery);
    if (xf == null || !mounted) return;
    try {
      final compressed = await PhotoCompressor.compressToWebP(xf.path);
      if (mounted) setState(() => _stagedImagePath = compressed.filePath);
    } catch (_) {
      if (mounted) setState(() => _stagedImagePath = xf.path);
    }
  }

  Future<void> _openMentionPicker() async {
    final isArabic = ref.read(appPreferencesProvider).isArabic;
    final opts = await ref.read(chatReferenceOptionsProvider.future);
    if (!mounted) return;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final chosen = await showModalBottomSheet<ChatMemberModel>(
      context: context,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: 500),
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 12),
          const SheetHandle(),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 10),
            child: Row(
              children: [
                Text(
                  isArabic ? 'منشن زميل (@)' : 'Mention teammate (@)',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: AppColors.border(isDark)),
          Flexible(
            child: ListView.builder(
              shrinkWrap: true,
              padding: const EdgeInsets.all(12),
              itemCount: opts.users.length,
              itemBuilder: (context, i) {
                final u = opts.users[i];
                return ListTile(
                  leading: AvatarCircle(name: u.displayName, size: 34),
                  title: Text(
                    u.displayName,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text('@${u.username}'),
                  onTap: () => Navigator.of(ctx).pop(u),
                );
              },
            ),
          ),
        ],
      ),
    );

    if (chosen != null && mounted) {
      final cur = _draftCtrl.text;
      final prefix = cur.isEmpty || cur.endsWith(' ') ? '' : ' ';
      _draftCtrl.text = '$cur$prefix@${chosen.username} ';
      _draftCtrl.selection = TextSelection.fromPosition(
        TextPosition(offset: _draftCtrl.text.length),
      );
    }
  }

  Future<void> _openReferencePicker() async {
    final isArabic = ref.read(appPreferencesProvider).isArabic;
    final opts = await ref.read(chatReferenceOptionsProvider.future);
    if (!mounted) return;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: 560),
      builder: (ctx) => DefaultTabController(
        length: 2,
        child: DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.65,
          minChildSize: 0.4,
          maxChildSize: 0.88,
          builder: (ctx, scrollCtrl) => Column(
            children: [
              const SizedBox(height: 12),
              const SheetHandle(),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 4),
                child: Row(
                  children: [
                    Text(
                      isArabic
                          ? 'إشارة إلى تحديث أو مشروع (#)'
                          : 'Tag Update or Project (#)',
                      style: const TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              TabBar(
                labelColor: AppColors.primaryBlue,
                indicatorColor: AppColors.primaryBlue,
                tabs: [
                  Tab(
                    text: isArabic
                        ? 'أحدث التحديثات (${opts.updates.length})'
                        : 'Recent Updates (${opts.updates.length})',
                  ),
                  Tab(
                    text: isArabic
                        ? 'المشاريع (${opts.projects.length})'
                        : 'Projects (${opts.projects.length})',
                  ),
                ],
              ),
              Divider(height: 1, color: AppColors.border(isDark)),
              Expanded(
                child: TabBarView(
                  children: [
                    ListView.separated(
                      controller: scrollCtrl,
                      padding: const EdgeInsets.all(14),
                      itemCount: opts.updates.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (context, idx) {
                        final u = opts.updates[idx];
                        return AppCard(
                          onTap: () {
                            setState(() {
                              _selectedUpdate = u;
                              _selectedProject = null;
                            });
                            Navigator.of(ctx).pop();
                          },
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  StatusPill(
                                    compact: true,
                                    label: u.projectCode,
                                    color: AppColors.primaryBlue,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      u.authorName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 12.5,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                u.description,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 13),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                    ListView.separated(
                      padding: const EdgeInsets.all(14),
                      itemCount: opts.projects.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (context, idx) {
                        final p = opts.projects[idx];
                        return AppCard(
                          onTap: () {
                            setState(() {
                              _selectedProject = p;
                              _selectedUpdate = null;
                            });
                            Navigator.of(ctx).pop();
                          },
                          padding: const EdgeInsets.all(12),
                          child: Row(
                            children: [
                              StatusPill(
                                compact: true,
                                label: p.code,
                                color: AppColors.primaryBlue,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  p.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13.5,
                                  ),
                                ),
                              ),
                              Text(
                                '${p.progressPercent}%',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 12,
                                  fontFeatures: AppTheme.tabularNums,
                                ),
                              ),
                            ],
                          ),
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
    );
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = ref.watch(appPreferencesProvider).isArabic;
    final meId = ref.watch(authProvider).user?.id ?? 0;
    final api = ref.read(apiClientProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = AppColors.textSecondary(isDark);

    final liveRoom = ref
            .watch(chatRoomsStateProvider)
            .rooms
            .where((r) => r.id == widget.roomId)
            .firstOrNull ??
        _room;

    return Column(
      children: [
        // Wide Tablet Split-Pane Header Bar
        if (widget.showHeaderBar && liveRoom != null) ...[
          Container(
            height: 62,
            padding: const EdgeInsets.symmetric(horizontal: 18),
            color: AppColors.surface(isDark),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: liveRoom.isGroup
                          ? const [AppColors.primaryBlue, Color(0xFF06B6D4)]
                          : const [Color(0xFF1E293B), Color(0xFF334155)],
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  alignment: Alignment.center,
                  child: liveRoom.isGroup
                      ? const Icon(Icons.groups_rounded,
                          color: Colors.white, size: 20)
                      : Text(
                          _initials(liveRoom.localizedTitle(isArabic)),
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                          ),
                        ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        liveRoom.localizedTitle(isArabic),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        liveRoom.isGroup
                            ? (isArabic
                                ? '${liveRoom.membersCount} عضو في الفريق · @منشن أو #تحديث'
                                : '${liveRoom.membersCount} team members · @mention or #update')
                            : (liveRoom.otherUser != null
                                ? '@${liveRoom.otherUser!.username}'
                                : ''),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11.5, color: muted),
                      ),
                    ],
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: () => ref
                      .read(chatRoomsStateProvider.notifier)
                      .toggleRoomMute(liveRoom.id, !liveRoom.isMuted),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 36),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    foregroundColor:
                        liveRoom.isMuted ? AppColors.warning : null,
                  ),
                  icon: Icon(
                    liveRoom.isMuted
                        ? Icons.volume_off_rounded
                        : Icons.notifications_outlined,
                    size: 16,
                  ),
                  label: Text(
                    liveRoom.isMuted
                        ? (isArabic ? 'مكتوم' : 'Muted')
                        : (isArabic ? 'كتم' : 'Mute'),
                    style: const TextStyle(fontSize: 12.5),
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: AppColors.border(isDark)),
        ],

        // Scrollable WhatsApp Messages List
        Expanded(
          child: Container(
            color: isDark ? const Color(0xFF090D16) : const Color(0xFFF1F5F9),
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _messages.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 420),
                            child: EmptyStateView(
                              icon: Icons.chat_bubble_outline_rounded,
                              title: isArabic
                                  ? 'ابدأ المحادثة الآن'
                                  : 'Start chatting',
                              subtitle: isArabic
                                  ? 'اكتب رسالة لأي عضو (حتى لو أوفلاين)، أو منشن زميل بـ @، أو اربط تحديث مشروع بـ #.'
                                  : 'Send a message anytime (even to offline teammates), @mention a colleague, or tag a project/update with #.',
                            ),
                          ),
                        ),
                      )
                    : ListView.builder(
                        controller: _scrollCtrl,
                        padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
                        itemCount: _messages.length,
                        itemBuilder: (context, idx) {
                          final m = _messages[idx];
                          final isMine = m.senderId == meId;
                          return _WhatsAppBubble(
                            message: m,
                            isMine: isMine,
                            isGroup: liveRoom?.isGroup ?? false,
                            isArabic: isArabic,
                            resolveUrl: api.resolveMediaUrl,
                            onReply: () => setState(() => _replyTo = m),
                            onOpenProject: (pid) =>
                                context.push('/projects/$pid'),
                          );
                        },
                      ),
          ),
        ),

        // Staged Reply / Reference / Photo Preview Strip
        if (_replyTo != null ||
            _selectedUpdate != null ||
            _selectedProject != null ||
            _stagedImagePath != null)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.subtle(isDark),
              border: Border(
                top: BorderSide(color: AppColors.border(isDark)),
              ),
            ),
            child: Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                if (_replyTo != null)
                  _AttachmentChip(
                    icon: Icons.reply_rounded,
                    color: AppColors.primaryBlue,
                    label: '${_replyTo!.senderName}: ${_replyTo!.body}',
                    onRemove: () => setState(() => _replyTo = null),
                  ),
                if (_selectedUpdate != null)
                  _AttachmentChip(
                    icon: Icons.link_rounded,
                    color: AppColors.warning,
                    label:
                        '[${_selectedUpdate!.projectCode}] ${_selectedUpdate!.description}',
                    onRemove: () => setState(() => _selectedUpdate = null),
                  ),
                if (_selectedUpdate == null && _selectedProject != null)
                  _AttachmentChip(
                    icon: Icons.folder_rounded,
                    color: AppColors.primaryBlue,
                    label:
                        '[${_selectedProject!.code}] ${_selectedProject!.title}',
                    onRemove: () => setState(() => _selectedProject = null),
                  ),
                if (_stagedImagePath != null)
                  _AttachmentChip(
                    icon: Icons.image_rounded,
                    color: AppColors.success,
                    label: isArabic ? 'صورة مرفقة' : 'Photo attached',
                    onRemove: () => setState(() => _stagedImagePath = null),
                  ),
              ],
            ),
          ),

        // Sticky Bottom WhatsApp Composer Bar
        Container(
          decoration: BoxDecoration(
            color: AppColors.surface(isDark),
            border: Border(top: BorderSide(color: AppColors.border(isDark))),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  _ComposerIconBtn(
                    tooltip: isArabic ? 'منشن زميل (@)' : 'Mention (@)',
                    onTap: _openMentionPicker,
                    child: const Text(
                      '@',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                        color: AppColors.primaryBlue,
                      ),
                    ),
                  ),
                  const SizedBox(width: 5),
                  _ComposerIconBtn(
                    tooltip: isArabic
                        ? 'إشارة إلى تحديث أو مشروع'
                        : 'Tag update or project',
                    onTap: _openReferencePicker,
                    child: const Icon(
                      Icons.tag_rounded,
                      size: 18,
                      color: AppColors.warning,
                    ),
                  ),
                  const SizedBox(width: 5),
                  _ComposerIconBtn(
                    tooltip: isArabic ? 'إرفاق صورة' : 'Attach photo',
                    onTap: _pickPhoto,
                    child: const Icon(
                      Icons.image_outlined,
                      size: 18,
                      color: AppColors.success,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _draftCtrl,
                      minLines: 1,
                      maxLines: 4,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      decoration: InputDecoration(
                        hintText: isArabic
                            ? 'اكتب رسالة...'
                            : 'Type a message...',
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 11,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 44,
                    height: 44,
                    child: FilledButton(
                      onPressed: _sending ? null : _send,
                      style: FilledButton.styleFrom(
                        padding: EdgeInsets.zero,
                        minimumSize: const Size(44, 44),
                        shape: const CircleBorder(),
                      ),
                      child: _sending
                          ? const SizedBox(
                              width: 17,
                              height: 17,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.send_rounded, size: 19),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _WhatsAppBubble extends StatelessWidget {
  const _WhatsAppBubble({
    required this.message,
    required this.isMine,
    required this.isGroup,
    required this.isArabic,
    required this.resolveUrl,
    required this.onReply,
    required this.onOpenProject,
  });

  final ChatMessageModel message;
  final bool isMine;
  final bool isGroup;
  final bool isArabic;
  final String Function(String?) resolveUrl;
  final VoidCallback onReply;
  final ValueChanged<int> onOpenProject;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dt = DateTime.tryParse(message.createdAt)?.toLocal();
    final timeStr = dt != null ? DateFormat('HH:mm').format(dt) : '';

    final refPid =
        message.referencedUpdate?.projectId ?? message.referencedProject?.id;

    return Align(
      alignment: isMine
          ? AlignmentDirectional.centerEnd
          : AlignmentDirectional.centerStart,
      child: GestureDetector(
        onLongPress: onReply,
        child: Container(
          margin: const EdgeInsets.only(bottom: 9),
          constraints: BoxConstraints(
            maxWidth: MediaQuery.sizeOf(context).width >= 860 ? 520 : 300,
          ),
          padding: const EdgeInsets.fromLTRB(13, 9, 13, 7),
          decoration: BoxDecoration(
            color: isMine ? AppColors.primaryBlue : AppColors.surface(isDark),
            borderRadius: BorderRadiusDirectional.only(
              topStart: const Radius.circular(16),
              topEnd: const Radius.circular(16),
              bottomStart: Radius.circular(isMine ? 16 : 4),
              bottomEnd: Radius.circular(isMine ? 4 : 16),
            ),
            border: isMine ? null : Border.all(color: AppColors.border(isDark)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (isGroup && !isMine) ...[
                Text(
                  message.senderName,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primaryBlue,
                  ),
                ),
                const SizedBox(height: 3),
              ],
              if (message.replyTo != null) ...[
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 7),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: isMine
                        ? Colors.white.withValues(alpha: 0.14)
                        : AppColors.subtle(isDark),
                    borderRadius: BorderRadius.circular(10),
                    border: BorderDirectional(
                      start: BorderSide(
                        color: isMine
                            ? const Color(0xFF7DD3FC)
                            : AppColors.primaryBlue,
                        width: 3,
                      ),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        message.replyTo!.senderName,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: isMine ? Colors.white : AppColors.primaryBlue,
                        ),
                      ),
                      Text(
                        message.replyTo!.body,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: isMine
                              ? Colors.white.withValues(alpha: 0.85)
                              : AppColors.textSecondary(isDark),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if ((message.referencedUpdate != null ||
                      message.referencedProject != null) &&
                  refPid != null) ...[
                InkWell(
                  borderRadius: BorderRadius.circular(11),
                  onTap: () => onOpenProject(refPid),
                  child: Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: 7),
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: isMine
                          ? Colors.white.withValues(alpha: 0.15)
                          : AppColors.pillPalette(
                              AppColors.primaryBlue,
                              isDark: isDark,
                            ).bg,
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(
                        color: isMine
                            ? Colors.white.withValues(alpha: 0.25)
                            : AppColors.primaryBlue.withValues(alpha: 0.28),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.link_rounded,
                              size: 14,
                              color:
                                  isMine ? Colors.white : AppColors.primaryBlue,
                            ),
                            const SizedBox(width: 5),
                            Expanded(
                              child: Text(
                                message.referencedUpdate != null
                                    ? '[${message.referencedUpdate!.projectCode}] ${isArabic ? 'تحديث ميداني' : 'Field Update'}'
                                    : '[${message.referencedProject!.code}] ${message.referencedProject!.title}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                  color: isMine
                                      ? Colors.white
                                      : AppColors.primaryBlue,
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (message.referencedUpdate != null) ...[
                          const SizedBox(height: 3),
                          Text(
                            '${message.referencedUpdate!.authorName}: ${message.referencedUpdate!.description}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              color: isMine
                                  ? Colors.white.withValues(alpha: 0.9)
                                  : AppColors.textPrimary(isDark),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
              if (message.imageUrl.isNotEmpty) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(11),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 220),
                    child: CachedNetworkImage(
                      imageUrl: resolveUrl(message.imageUrl),
                      fit: BoxFit.cover,
                      errorWidget: (_, __, ___) => const Padding(
                        padding: EdgeInsets.all(12),
                        child: Icon(Icons.broken_image_outlined),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
              ],
              if (message.body.isNotEmpty)
                Text(
                  message.body,
                  style: TextStyle(
                    fontSize: 13.5,
                    height: 1.45,
                    color:
                        isMine ? Colors.white : AppColors.textPrimary(isDark),
                  ),
                ),
              const SizedBox(height: 4),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  InkWell(
                    onTap: onReply,
                    child: Icon(
                      Icons.reply_rounded,
                      size: 13,
                      color: isMine
                          ? Colors.white.withValues(alpha: 0.72)
                          : AppColors.textSecondary(isDark),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    timeStr,
                    style: TextStyle(
                      fontSize: 10.5,
                      color: isMine
                          ? Colors.white.withValues(alpha: 0.8)
                          : AppColors.textSecondary(isDark),
                      fontFeatures: AppTheme.tabularNums,
                    ),
                  ),
                  if (isMine) ...[
                    const SizedBox(width: 4),
                    Icon(
                      message.isPending
                          ? Icons.schedule_rounded
                          : Icons.done_all_rounded,
                      size: 14,
                      color: message.isPending
                          ? const Color(0xFFFDE68A)
                          : const Color(0xFFBAE6FD),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ComposerIconBtn extends StatelessWidget {
  const _ComposerIconBtn({
    required this.tooltip,
    required this.onTap,
    required this.child,
  });

  final String tooltip;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: AppColors.subtle(isDark),
        borderRadius: BorderRadius.circular(11),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            width: 38,
            height: 42,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(11),
              border: Border.all(color: AppColors.border(isDark)),
            ),
            alignment: Alignment.center,
            child: child,
          ),
        ),
      ),
    );
  }
}

class _AttachmentChip extends StatelessWidget {
  const _AttachmentChip({
    required this.icon,
    required this.color,
    required this.label,
    required this.onRemove,
  });

  final IconData icon;
  final Color color;
  final String label;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final pal = AppColors.pillPalette(color, isDark: isDark);
    return Container(
      constraints: const BoxConstraints(maxWidth: 260),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: pal.bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: pal.text),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: pal.text,
              ),
            ),
          ),
          const SizedBox(width: 4),
          InkWell(
            onTap: onRemove,
            child: Icon(Icons.close_rounded, size: 14, color: pal.text),
          ),
        ],
      ),
    );
  }
}

String _initials(String name) {
  final parts =
      name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty) return 'U';
  if (parts.length == 1) {
    return parts.first.length >= 2
        ? parts.first.substring(0, 2).toUpperCase()
        : parts.first.toUpperCase();
  }
  return '${parts.first[0]}${parts[1][0]}'.toUpperCase();
}
