import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:industrial_proj_mgmt/core/config/app_preferences.dart';
import 'package:industrial_proj_mgmt/core/config/connection_manager.dart';
import 'package:industrial_proj_mgmt/core/l10n/generated/app_localizations.dart';
import 'package:industrial_proj_mgmt/core/sync/photo_compressor.dart';
import 'package:industrial_proj_mgmt/core/theme/app_theme.dart';
import 'package:industrial_proj_mgmt/features/auth/login_screen.dart';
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
}
