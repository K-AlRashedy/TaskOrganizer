import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:industrial_proj_mgmt/core/config/app_preferences.dart';
import 'package:industrial_proj_mgmt/core/config/app_router.dart';
import 'package:industrial_proj_mgmt/core/config/connection_manager.dart';
import 'package:industrial_proj_mgmt/core/l10n/generated/app_localizations.dart';
import 'package:industrial_proj_mgmt/core/sync/photo_compressor.dart';
import 'package:industrial_proj_mgmt/core/theme/app_theme.dart';
import 'package:industrial_proj_mgmt/features/auth/login_screen.dart';
import 'package:industrial_proj_mgmt/features/auth/qr_scanner_screen.dart';
import 'package:industrial_proj_mgmt/features/chat/chat_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.handler);

  final Future<ResponseBody> Function(RequestOptions options) handler;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) =>
      handler(options);
}

void main() {
  test('Smart Dual-URL ConnectionManager resolves LAN -> Remote -> Offline cleanly',
      () async {
    SharedPreferences.setMockInitialValues({
      'server_lan_url': 'http://192.168.1.50:8000',
      'server_remote_url': 'https://factory.tail1234.ts.net',
    });
    final prefs = await SharedPreferences.getInstance();

    bool lanUp = true;
    bool remoteUp = true;

    final dio = Dio();
    dio.httpClientAdapter = _FakeAdapter((opts) async {
      final url = opts.uri.toString();
      if (url.startsWith('http://192.168.1.50:8000') && lanUp) {
        return ResponseBody.fromString(
          jsonEncode({'status': 'ok', 'version': '1.0.0'}),
          200,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        );
      }
      if (url.startsWith('https://factory.tail1234.ts.net') && remoteUp) {
        return ResponseBody.fromString(
          jsonEncode({'status': 'ok', 'version': '1.0.0'}),
          200,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        );
      }
      throw DioException.connectionTimeout(
        timeout: const Duration(milliseconds: 100),
        requestOptions: opts,
      );
    });

    final manager = ConnectionManager(prefs, probeDio: dio);

    // 1. Both up -> prefers LAN
    expect(await manager.resolveActiveEndpoint(), ConnectionMode.lan);
    expect(manager.state.activeBaseUrl, 'http://192.168.1.50:8000');

    // 2. LAN drops -> failoverToRemote seamlessly switches to Tailscale Funnel HTTPS
    lanUp = false;
    expect(await manager.failoverToRemote(), isTrue);
    expect(manager.state.mode, ConnectionMode.remote);
    expect(manager.state.activeBaseUrl, 'https://factory.tail1234.ts.net');

    // 3. Both down -> Offline mode
    remoteUp = false;
    expect(await manager.resolveActiveEndpoint(), ConnectionMode.offline);
    expect(manager.state.isOnline, isFalse);
  });

  test('CompressedPhotoResult formats byte savings cleanly', () {
    expect(CompressedPhotoResult.formatBytes(4718592), '4.5 MB');
    expect(CompressedPhotoResult.formatBytes(138240), '135 KB');
  });

  testWidgets('LoginScreen renders in Arabic RTL and switches live to English LTR',
      (tester) async {
    SharedPreferences.setMockInitialValues({'app_locale_code': 'ar'});
    final prefs = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
        ],
        child: Consumer(
          builder: (context, ref, _) {
            final appPrefs = ref.watch(appPreferencesProvider);
            return MaterialApp(
              locale: appPrefs.locale,
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: const [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              theme: AppTheme.light(appPrefs.locale),
              home: const LoginScreen(),
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Default Arabic RTL
    expect(find.text('تسجيل الدخول'), findsOneWidget);
    expect(
      Directionality.of(tester.element(find.byType(LoginScreen))),
      TextDirection.rtl,
    );

    // Tap instant language switcher -> flips live to English LTR!
    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();

    expect(find.text('Sign In'), findsAtLeastNWidgets(1));
    expect(
      Directionality.of(tester.element(find.byType(LoginScreen))),
      TextDirection.ltr,
    );
  });

  testWidgets(
      'ChatHubScreen auto-opens Team Group on narrow 360dp phone and switches to Private DMs cleanly',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final cachedRoomsPayload = {
      'total_unread': 2,
      'mute_preferences': {
        'mute_all_chat': false,
        'mute_group_chat': false,
        'mute_direct_chat': false,
        'mute_system_alerts': false,
      },
      'rooms': [
        {
          'id': 1,
          'room_type': 'GROUP',
          'title_ar': 'جروب الفريق العام',
          'title_en': 'Team Group Chat',
          'members_count': 5,
          'is_muted': false,
          'unread_count': 1,
          'last_message_id': 10,
          'last_message_sender': 'Karim',
          'last_message_preview': 'تم الانتهاء من الصيانة',
          'last_message_at': '2026-11-28T18:00:00Z',
        },
        {
          'id': 2,
          'room_type': 'DIRECT',
          'title_ar': 'Karim Hassan',
          'title_en': 'Karim Hassan',
          'other_user': {
            'id': 2,
            'username': 'karim',
            'display_name': 'Karim Hassan',
            'role': 'ENGINEER',
            'job_title': 'Maintenance Engineer',
          },
          'members_count': 2,
          'is_muted': false,
          'unread_count': 1,
          'last_message_id': 11,
          'last_message_sender': 'Karim Hassan',
          'last_message_preview': 'ابعتلي التقرير لما تفضى',
          'last_message_at': '2026-11-28T18:05:00Z',
        },
      ],
      'team_members': [
        {
          'id': 2,
          'username': 'karim',
          'display_name': 'Karim Hassan',
          'role': 'ENGINEER',
          'job_title': 'Maintenance Engineer',
        },
        {
          'id': 3,
          'username': 'mahmoud',
          'display_name': 'Mahmoud Ali',
          'role': 'TECHNICIAN',
          'job_title': 'Mechanical Tech',
        },
      ],
    };

    SharedPreferences.setMockInitialValues({
      'app_locale_code': 'ar',
      'chat_cache_rooms_v1': jsonEncode(cachedRoomsPayload),
    });
    final prefs = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
        ],
        child: MaterialApp(
          locale: const Locale('ar'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          theme: AppTheme.light(const Locale('ar')),
          home: const ChatHubScreen(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    // Auto-opens directly into Team Group Chat with composer ready (zero extra tap!)
    expect(find.text('جروب الفريق'), findsAtLeastNWidgets(1));
    expect(find.text('رسائل خاصة'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);

    // Switch to Private DMs -> displays Quick Team Members rail (including offline teammates) + DM thread
    await tester.tap(find.text('رسائل خاصة'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Karim'), findsOneWidget);
    expect(find.text('Mahmoud'), findsOneWidget);
    expect(find.text('Karim Hassan'), findsOneWidget);
  });

  testWidgets(
      'MobileFiveTabBottomDock renders 5 tabs with center blue Chat hero button at 360dp width without overflow',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    int selected = 0;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ar'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        theme: AppTheme.light(const Locale('ar')),
        home: Scaffold(
          body: const SizedBox.expand(),
          bottomNavigationBar: MobileFiveTabBottomDock(
            selectedIndex: selected,
            chatUnread: 5,
            onSelect: (i) => selected = i,
            dashboardLabel: 'الرئيسية',
            projectsLabel: 'المشاريع',
            chatLabel: 'المحادثات',
            attendanceLabel: 'الحضور',
            reportsLabel: 'التقارير',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('الرئيسية'), findsOneWidget);
    expect(find.text('المشاريع'), findsOneWidget);
    expect(find.text('المحادثات'), findsOneWidget);
    expect(find.text('الحضور'), findsOneWidget);
    expect(find.text('التقارير'), findsOneWidget);
    expect(find.text('5'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.chat_bubble_rounded));
    expect(selected, 2);
  });

  test('ScannedServerConfig.tryParse handles BOM JSON, plain URLs, and query params', () {
    final bomJson = ScannedServerConfig.tryParse(
      '\uFEFF{"lan_url":"http://10.3.16.11:8000","remote_url":"https://sr-test.tail49059a.ts.net"}',
    );
    expect(bomJson, isNotNull);
    expect(bomJson!.lanUrl, 'http://10.3.16.11:8000');
    expect(bomJson.remoteUrl, 'https://sr-test.tail49059a.ts.net');

    final plainRemote =
        ScannedServerConfig.tryParse('https://sr-test.tail49059a.ts.net/dashboard/');
    expect(plainRemote, isNotNull);
    expect(plainRemote!.remoteUrl, 'https://sr-test.tail49059a.ts.net');
    expect(plainRemote.lanUrl, '');

    final plainLan = ScannedServerConfig.tryParse('http://10.3.16.11:8000/');
    expect(plainLan, isNotNull);
    expect(plainLan!.lanUrl, 'http://10.3.16.11:8000');
  });
}
