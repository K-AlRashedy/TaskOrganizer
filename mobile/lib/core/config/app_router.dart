import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/attendance/attendance_screen.dart';
import '../../features/auth/auth_provider.dart';
import '../../features/auth/login_screen.dart';
import '../../features/chat/chat_provider.dart';
import '../../features/chat/chat_screen.dart';
import '../../features/dashboard/dashboard_screen.dart';
import '../../features/documents/document_viewer_screen.dart';
import '../../features/projects/project_detail_screen.dart';
import '../../features/projects/projects_list_screen.dart';
import '../../features/reports/reports_screen.dart';
import '../../features/settings/settings_screen.dart';
import '../../features/tasks/tasks_hub_screen.dart';
import '../../features/updates/update_composer_screen.dart';
import '../l10n/generated/app_localizations.dart';
import '../l10n/l10n_helpers.dart';
import '../theme/app_theme.dart';
import '../widgets/responsive_layout.dart';
import '../widgets/ui_kit.dart';

class _RouterRefreshNotifier extends ChangeNotifier {
  void trigger() => notifyListeners();
}

final appRouterProvider = Provider<GoRouter>((ref) {
  final refreshNotifier = _RouterRefreshNotifier();
  ref.listen<AuthState>(authProvider, (_, __) => refreshNotifier.trigger());
  ref.onDispose(refreshNotifier.dispose);

  return GoRouter(
    initialLocation: '/',
    refreshListenable: refreshNotifier,
    redirect: (context, state) {
      final auth = ref.read(authProvider);
      if (auth.status == AuthStatus.initializing) {
        return null;
      }
      final loggingIn = state.matchedLocation == '/login';
      if (!auth.isAuthenticated && !loggingIn) {
        return '/login';
      }
      if (auth.isAuthenticated && loggingIn) {
        return '/';
      }
      return null;
    },
    routes: [
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginScreen(),
      ),
      ShellRoute(
        builder: (context, state, child) => _MainShellScaffold(
          location: state.uri.path,
          child: child,
        ),
        routes: [
          GoRoute(
            path: '/',
            builder: (context, state) => const DashboardScreen(),
          ),
          GoRoute(
            path: '/projects',
            builder: (context, state) => ProjectsListScreen(
              initialFilter: state.uri.queryParameters['filter'],
            ),
          ),
          GoRoute(
            path: '/chat',
            builder: (context, state) {
              final rid = int.tryParse(state.uri.queryParameters['room'] ?? '');
              return ChatHubScreen(initialRoomId: rid);
            },
          ),
          GoRoute(
            path: '/tasks',
            builder: (context, state) => TasksHubScreen(
              initialType: state.uri.queryParameters['type'] ?? 'ALL',
            ),
          ),
          GoRoute(
            path: '/attendance',
            builder: (context, state) => const AttendanceScreen(),
          ),
          GoRoute(
            path: '/reports',
            builder: (context, state) => const ReportsScreen(),
          ),
          GoRoute(
            path: '/settings',
            builder: (context, state) => const SettingsScreen(),
          ),
        ],
      ),
      GoRoute(
        path: '/chat/:roomId',
        builder: (context, state) {
          final rid = int.tryParse(state.pathParameters['roomId'] ?? '') ?? 0;
          return ChatThreadScreen(roomId: rid);
        },
      ),
      GoRoute(
        path: '/projects/:id',
        builder: (context, state) {
          final id = int.tryParse(state.pathParameters['id'] ?? '') ?? 0;
          return ProjectDetailScreen(projectId: id);
        },
      ),
      GoRoute(
        path: '/projects/:id/documents/:docId',
        builder: (context, state) {
          final id = int.tryParse(state.pathParameters['id'] ?? '') ?? 0;
          final docId = int.tryParse(state.pathParameters['docId'] ?? '') ?? 0;
          final v = int.tryParse(state.uri.queryParameters['v'] ?? '');
          return DocumentViewerScreen(
            projectId: id,
            documentId: docId,
            initialVersion: v,
          );
        },
      ),
      GoRoute(
        path: '/my-tasks',
        builder: (context, state) => const TasksHubScreen(initialType: 'ALL'),
      ),
      GoRoute(
        path: '/side-tasks',
        builder: (context, state) => const TasksHubScreen(initialType: 'SIDE'),
      ),
      GoRoute(
        path: '/updates/new',
        builder: (context, state) {
          final pid = int.tryParse(
            state.uri.queryParameters['projectId'] ?? '',
          );
          final tid = int.tryParse(
            state.uri.queryParameters['taskId'] ?? '',
          );
          return UpdateComposerScreen(
            initialProjectId: pid,
            initialTaskId: tid,
          );
        },
      ),
    ],
  );
});

class _MainShellScaffold extends ConsumerWidget {
  const _MainShellScaffold({
    required this.location,
    required this.child,
  });

  final String location;
  final Widget child;

  int _selectedIndex() {
    if (location.startsWith('/projects')) return 1;
    if (location.startsWith('/chat')) return 2;
    if (location.startsWith('/tasks')) return 3;
    if (location.startsWith('/reports')) return 4;
    if (location.startsWith('/settings')) return 5;
    if (location.startsWith('/attendance')) return 6;
    return 0;
  }

  void _navigate(BuildContext context, int target) {
    switch (target) {
      case 0:
        context.go('/');
        break;
      case 1:
        context.go('/projects');
        break;
      case 2:
        context.go('/chat');
        break;
      case 3:
        context.go('/tasks');
        break;
      case 4:
        context.go('/reports');
        break;
      case 5:
        context.go('/settings');
        break;
      case 6:
        context.go('/attendance');
        break;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final user = ref.watch(authProvider).user;
    final chatUnread = ref.watch(chatTotalUnreadProvider);
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final chatLabel = isArabic ? 'المحادثات' : 'Chat';
    final idx = _selectedIndex();
    final isTabletOrWider = AppBreakpoints.isTabletOrWider(context);
    final isWide = AppBreakpoints.isWide(context);

    // TABLET & WIDE SCREEN SHELL: Sleek Executive Dark-Slate Sidebar (matches Web Dashboard)
    if (isTabletOrWider) {
      final navItems = [
        (
          index: 0,
          label: l10n.navDashboard,
          icon: Icons.space_dashboard_outlined,
          activeIcon: Icons.space_dashboard_rounded,
          badge: 0,
        ),
        (
          index: 1,
          label: l10n.navProjects,
          icon: Icons.folder_outlined,
          activeIcon: Icons.folder_rounded,
          badge: 0,
        ),
        (
          index: 2,
          label: chatLabel,
          icon: Icons.chat_bubble_outline_rounded,
          activeIcon: Icons.chat_bubble_rounded,
          badge: chatUnread,
        ),
        (
          index: 3,
          label: isArabic ? 'المهام' : 'Tasks',
          icon: Icons.checklist_outlined,
          activeIcon: Icons.checklist_rounded,
          badge: 0,
        ),
        (
          index: 6,
          label: l10n.navAttendance,
          icon: Icons.fact_check_outlined,
          activeIcon: Icons.fact_check_rounded,
          badge: 0,
        ),
        (
          index: 4,
          label: l10n.navReports,
          icon: Icons.assessment_outlined,
          activeIcon: Icons.assessment_rounded,
          badge: 0,
        ),
        (
          index: 5,
          label: l10n.navSettings,
          icon: Icons.settings_outlined,
          activeIcon: Icons.settings_rounded,
          badge: 0,
        ),
      ];

      final sidebarWidth = isWide ? 248.0 : 80.0;

      return Scaffold(
        body: Row(
          children: [
            // Persistent Dark-Slate Executive Sidebar (#0B1120)
            Container(
              width: sidebarWidth,
              decoration: const BoxDecoration(
                color: Color(0xFF0B1120),
                border: BorderDirectional(
                  end: BorderSide(color: Color(0xFF1E293B), width: 1),
                ),
              ),
              child: SafeArea(
                child: Column(
                  crossAxisAlignment: isWide
                      ? CrossAxisAlignment.stretch
                      : CrossAxisAlignment.center,
                  children: [
                    // Brand Identity Header
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                        isWide ? 18 : 12,
                        18,
                        isWide ? 18 : 12,
                        16,
                      ),
                      child: Row(
                        mainAxisAlignment: isWide
                            ? MainAxisAlignment.start
                            : MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(11),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.16),
                              ),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: Image.asset(
                              'assets/images/app_logo.png',
                              fit: BoxFit.cover,
                            ),
                          ),
                          if (isWide) ...[
                            const SizedBox(width: 11),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    l10n.appTitle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: -0.2,
                                    ),
                                  ),
                                  const SizedBox(height: 1),
                                  Text(
                                    l10n.appSubtitle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: Colors.white.withValues(alpha: 0.5),
                                      fontSize: 11,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),

                    // Primary + Log Update CTA inside Sidebar
                    if (user?.canLogUpdates ?? false)
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                          isWide ? 14 : 12,
                          0,
                          isWide ? 14 : 12,
                          14,
                        ),
                        child: SizedBox(
                          height: 44,
                          width: isWide ? double.infinity : 48,
                          child: FilledButton(
                            onPressed: () => context.push('/updates/new'),
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.primaryBlue,
                              padding: EdgeInsets.symmetric(
                                horizontal: isWide ? 14 : 0,
                              ),
                              minimumSize: Size(isWide ? 0 : 48, 44),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(Icons.add_rounded, size: 19),
                                if (isWide) ...[
                                  const SizedBox(width: 7),
                                  Flexible(
                                    child: Text(
                                      l10n.actionLogUpdate,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),

                    const Divider(height: 1, color: Color(0xFF1E293B)),
                    const SizedBox(height: 12),

                    // Navigation Links
                    Expanded(
                      child: ListView(
                        padding: EdgeInsets.symmetric(
                          horizontal: isWide ? 12 : 10,
                        ),
                        children: navItems.map((item) {
                          final active = idx == item.index;
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Tooltip(
                              message: isWide ? '' : item.label,
                              child: Material(
                                color: active
                                    ? AppColors.primaryBlue
                                        .withValues(alpha: 0.18)
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(12),
                                clipBehavior: Clip.antiAlias,
                                child: InkWell(
                                  onTap: () => _navigate(context, item.index),
                                  hoverColor:
                                      Colors.white.withValues(alpha: 0.05),
                                  child: Container(
                                    height: 46,
                                    padding: EdgeInsets.symmetric(
                                      horizontal: isWide ? 12 : 0,
                                    ),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(12),
                                      border: active
                                          ? Border.all(
                                              color: AppColors.primaryBlue
                                                  .withValues(alpha: 0.35),
                                            )
                                          : null,
                                    ),
                                    child: Row(
                                      mainAxisAlignment: isWide
                                          ? MainAxisAlignment.start
                                          : MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          active ? item.activeIcon : item.icon,
                                          size: 20,
                                          color: active
                                              ? const Color(0xFF60A5FA)
                                              : const Color(0xFF94A3B8),
                                        ),
                                        if (isWide) ...[
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Text(
                                              item.label,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 13.5,
                                                fontWeight: active
                                                    ? FontWeight.w700
                                                    : FontWeight.w500,
                                                color: active
                                                    ? Colors.white
                                                    : const Color(0xFF94A3B8),
                                              ),
                                            ),
                                          ),
                                          if (item.badge > 0)
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 7,
                                                vertical: 2,
                                              ),
                                              decoration: BoxDecoration(
                                                color: AppColors.success,
                                                borderRadius:
                                                    BorderRadius.circular(999),
                                              ),
                                              child: Text(
                                                item.badge > 99
                                                    ? '99+'
                                                    : '${item.badge}',
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.w800,
                                                ),
                                              ),
                                            )
                                          else if (active)
                                            Container(
                                              width: 6,
                                              height: 6,
                                              decoration: const BoxDecoration(
                                                color: Color(0xFF3B82F6),
                                                shape: BoxShape.circle,
                                              ),
                                            ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),

                    // Bottom User Profile Card inside Sidebar
                    if (user != null)
                      Padding(
                        padding: EdgeInsets.all(isWide ? 12 : 10),
                        child: Material(
                          color: Colors.white.withValues(alpha: 0.04),
                          borderRadius: BorderRadius.circular(14),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: () => context.go('/settings'),
                            child: Container(
                              padding: EdgeInsets.all(isWide ? 10 : 8),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: const Color(0xFF1E293B),
                                ),
                              ),
                              child: Row(
                                mainAxisAlignment: isWide
                                    ? MainAxisAlignment.start
                                    : MainAxisAlignment.center,
                                children: [
                                  AvatarCircle(
                                    name: user.displayName,
                                    size: 34,
                                    solid: true,
                                  ),
                                  if (isWide) ...[
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            user.displayName,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          Text(
                                            L10nLabels.role(l10n, user.role),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              color: Color(0xFF94A3B8),
                                              fontSize: 11,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),

            // Active Page Content Area
            Expanded(child: child),
          ],
        ),
      );
    }

    // PHONE SHELL (< 700dp): Flagship 5-Tab Bottom Dock with Raised Royal-Blue Center Chat Hero Button
    final showLogFab = (user?.canLogUpdates ?? false) && (idx == 0 || idx == 1);
    final bottomNavIdx = idx > 4 ? 0 : idx;

    return Scaffold(
      body: child,
      floatingActionButton: showLogFab
          ? Container(
              margin: const EdgeInsets.only(bottom: 6),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.primaryBlue.withValues(alpha: 0.28),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: FloatingActionButton.extended(
                elevation: 0,
                onPressed: () => context.push('/updates/new'),
                icon: const Icon(Icons.add_rounded, size: 20),
                label: Text(
                  l10n.actionLogUpdate,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                  ),
                ),
              ),
            )
          : null,
      bottomNavigationBar: idx == 5
          ? null
          : MobileFiveTabBottomDock(
              selectedIndex: bottomNavIdx,
              chatUnread: chatUnread,
              onSelect: (target) => _navigate(context, target),
              dashboardLabel: l10n.navDashboard,
              projectsLabel: l10n.navProjects,
              chatLabel: chatLabel,
              attendanceLabel: isArabic ? 'المهام' : 'Tasks',
              reportsLabel: l10n.navReports,
            ),
    );
  }
}

/// Bespoke 5-tab Mobile Bottom Dock (< 700dp only) featuring a prominent raised
/// royal-blue circular Chat hero button dead-center between Dashboard/Projects and Attendance/Reports.
class MobileFiveTabBottomDock extends StatelessWidget {
  const MobileFiveTabBottomDock({
    required this.selectedIndex,
    required this.chatUnread,
    required this.onSelect,
    required this.dashboardLabel,
    required this.projectsLabel,
    required this.chatLabel,
    required this.attendanceLabel,
    required this.reportsLabel,
  });

  final int selectedIndex;
  final int chatUnread;
  final ValueChanged<int> onSelect;
  final String dashboardLabel;
  final String projectsLabel;
  final String chatLabel;
  final String attendanceLabel;
  final String reportsLabel;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = AppColors.surface(isDark);
    final border = AppColors.border(isDark);
    final chatActive = selectedIndex == 2;

    return Container(
      decoration: BoxDecoration(
        color: surface,
        border: Border(top: BorderSide(color: border, width: 1)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.06),
            blurRadius: 18,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 68,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: _DockNavItem(
                  icon: Icons.space_dashboard_outlined,
                  activeIcon: Icons.space_dashboard_rounded,
                  label: dashboardLabel,
                  active: selectedIndex == 0,
                  onTap: () => onSelect(0),
                ),
              ),
              Expanded(
                child: _DockNavItem(
                  icon: Icons.folder_outlined,
                  activeIcon: Icons.folder_rounded,
                  label: projectsLabel,
                  active: selectedIndex == 1,
                  onTap: () => onSelect(1),
                ),
              ),

              // CENTER HERO CHAT BUTTON (Big Glowing Royal-Blue Circle)
              SizedBox(
                width: 82,
                child: Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.topCenter,
                  children: [
                    Positioned(
                      top: -18,
                      child: GestureDetector(
                        onTap: () => onSelect(2),
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              width: 58,
                              height: 58,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: chatActive
                                      ? const [
                                          Color(0xFF2563EB),
                                          Color(0xFF1D4ED8),
                                        ]
                                      : const [
                                          Color(0xFF3B82F6),
                                          Color(0xFF2563EB),
                                        ],
                                ),
                                border: Border.all(
                                  color: surface,
                                  width: 3.5,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: AppColors.primaryBlue.withValues(
                                      alpha: chatActive ? 0.45 : 0.32,
                                    ),
                                    blurRadius: chatActive ? 18 : 14,
                                    offset: const Offset(0, 5),
                                  ),
                                ],
                              ),
                              alignment: Alignment.center,
                              child: const Icon(
                                Icons.chat_bubble_rounded,
                                color: Colors.white,
                                size: 26,
                              ),
                            ),
                            if (chatUnread > 0)
                              PositionedDirectional(
                                top: 0,
                                end: -2,
                                child: Container(
                                  constraints: const BoxConstraints(
                                    minWidth: 20,
                                    minHeight: 20,
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.success,
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: surface,
                                      width: 2,
                                    ),
                                  ),
                                  alignment: Alignment.center,
                                  child: Text(
                                    chatUnread > 99 ? '99+' : '$chatUnread',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                      fontFeatures: AppTheme.tabularNums,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    Positioned(
                      bottom: 7,
                      left: 0,
                      right: 0,
                      child: GestureDetector(
                        onTap: () => onSelect(2),
                        child: Text(
                          chatLabel,
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight:
                                chatActive ? FontWeight.w800 : FontWeight.w700,
                            color: chatActive
                                ? AppColors.primaryBlue
                                : AppColors.textSecondary(isDark),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              Expanded(
                child: _DockNavItem(
                  icon: Icons.checklist_outlined,
                  activeIcon: Icons.checklist_rounded,
                  label: attendanceLabel,
                  active: selectedIndex == 3,
                  onTap: () => onSelect(3),
                ),
              ),
              Expanded(
                child: _DockNavItem(
                  icon: Icons.assessment_outlined,
                  activeIcon: Icons.assessment_rounded,
                  label: reportsLabel,
                  active: selectedIndex == 4,
                  onTap: () => onSelect(4),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DockNavItem extends StatelessWidget {
  const _DockNavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fg = active ? AppColors.primaryBlue : AppColors.textSecondary(isDark);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: active
                  ? AppColors.pillPalette(AppColors.primaryBlue, isDark: isDark)
                      .bg
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Icon(active ? activeIcon : icon, size: 21, color: fg),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: active ? FontWeight.w800 : FontWeight.w600,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}
