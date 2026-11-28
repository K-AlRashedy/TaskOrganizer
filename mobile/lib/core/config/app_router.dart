import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/attendance/attendance_screen.dart';
import '../../features/auth/auth_provider.dart';
import '../../features/auth/login_screen.dart';
import '../../features/chat/chat_provider.dart';
import '../../features/chat/chat_screen.dart';
import '../../features/dashboard/dashboard_screen.dart';
import '../../features/projects/project_detail_screen.dart';
import '../../features/projects/projects_list_screen.dart';
import '../../features/reports/reports_screen.dart';
import '../../features/settings/settings_screen.dart';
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
        path: '/updates/new',
        builder: (context, state) {
          final pid = int.tryParse(
            state.uri.queryParameters['projectId'] ?? '',
          );
          return UpdateComposerScreen(initialProjectId: pid);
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
    if (location.startsWith('/attendance')) return 3;
    if (location.startsWith('/reports')) return 4;
    if (location.startsWith('/settings')) return 5;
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
        context.go('/attendance');
        break;
      case 4:
        context.go('/reports');
        break;
      case 5:
        context.go('/settings');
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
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

    // PHONE SHELL (< 700dp): Crisp 5-Tab Bottom NavigationBar (incl. Chat) + Glowing FAB
    final showLogFab = (user?.canLogUpdates ?? false) && (idx == 0 || idx == 1);
    final bottomNavIdx = idx > 4 ? 0 : idx;

    return Scaffold(
      body: child,
      floatingActionButton: showLogFab
          ? Container(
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
          : Container(
              decoration: BoxDecoration(
                color: AppColors.surface(isDark),
                border: Border(
                  top: BorderSide(
                    color: AppColors.border(isDark),
                    width: 1,
                  ),
                ),
              ),
              child: NavigationBar(
                selectedIndex: bottomNavIdx,
                onDestinationSelected: (target) => _navigate(context, target),
                destinations: [
                  NavigationDestination(
                    icon: const Icon(Icons.space_dashboard_outlined),
                    selectedIcon: const Icon(Icons.space_dashboard_rounded),
                    label: l10n.navDashboard,
                  ),
                  NavigationDestination(
                    icon: const Icon(Icons.folder_outlined),
                    selectedIcon: const Icon(Icons.folder_rounded),
                    label: l10n.navProjects,
                  ),
                  NavigationDestination(
                    icon: Badge(
                      isLabelVisible: chatUnread > 0,
                      backgroundColor: AppColors.success,
                      label: Text(chatUnread > 99 ? '99+' : '$chatUnread'),
                      child: const Icon(Icons.chat_bubble_outline_rounded),
                    ),
                    selectedIcon: Badge(
                      isLabelVisible: chatUnread > 0,
                      backgroundColor: AppColors.success,
                      label: Text(chatUnread > 99 ? '99+' : '$chatUnread'),
                      child: const Icon(Icons.chat_bubble_rounded),
                    ),
                    label: chatLabel,
                  ),
                  NavigationDestination(
                    icon: const Icon(Icons.fact_check_outlined),
                    selectedIcon: const Icon(Icons.fact_check_rounded),
                    label: l10n.navAttendance,
                  ),
                  NavigationDestination(
                    icon: const Icon(Icons.assessment_outlined),
                    selectedIcon: const Icon(Icons.assessment_rounded),
                    label: l10n.navReports,
                  ),
                ],
              ),
            ),
    );
  }
}
