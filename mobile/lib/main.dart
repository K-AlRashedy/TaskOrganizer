import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/config/app_preferences.dart';
import 'core/config/app_router.dart';
import 'core/l10n/generated/app_localizations.dart';
import 'core/notifications/notification_service.dart';
import 'core/sync/sync_engine.dart';
import 'core/theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();

  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
      ],
      child: const IndustrialProjectsApp(),
    ),
  );
}

class IndustrialProjectsApp extends ConsumerStatefulWidget {
  const IndustrialProjectsApp({super.key});

  @override
  ConsumerState<IndustrialProjectsApp> createState() =>
      _IndustrialProjectsAppState();
}

class _IndustrialProjectsAppState extends ConsumerState<IndustrialProjectsApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.read(notificationCenterProvider.notifier).onAppResumed();
    }
  }

  @override
  Widget build(BuildContext context) {
    final prefs = ref.watch(appPreferencesProvider);
    final router = ref.watch(appRouterProvider);
    // Keep background SyncEngine & Live NotificationCenter mounted for full app lifetime
    ref.watch(syncEngineProvider);
    ref.watch(notificationCenterProvider);

    return MaterialApp.router(
      debugShowCheckedModeBanner: false,
      onGenerateTitle: (ctx) => AppLocalizations.of(ctx)!.appTitle,
      locale: prefs.locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: AppTheme.light(prefs.locale),
      darkTheme: AppTheme.dark(prefs.locale),
      themeMode: prefs.themeMode,
      routerConfig: router,
    );
  }
}
