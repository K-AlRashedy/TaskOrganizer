import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/app_preferences.dart';
import '../../core/config/connection_manager.dart';
import '../../core/l10n/generated/app_localizations.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/connection_status_pill.dart';
import 'auth_provider.dart';
import 'qr_scanner_screen.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _usernameCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  bool _obscurePassword = true;

  @override
  void dispose() {
    _usernameCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitLogin() async {
    if (!_formKey.currentState!.validate()) return;
    await ref.read(authProvider.notifier).login(
          username: _usernameCtrl.text,
          password: _passwordCtrl.text,
        );
  }

  Future<void> _openServerSettingsSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const _ServerSettingsBottomSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final auth = ref.watch(authProvider);
    final prefs = ref.watch(appPreferencesProvider);
    final conn = ref.watch(connectionManagerProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    String? errorMsg;
    if (auth.errorKey == 'invalid_credentials') {
      errorMsg = l10n.invalidCredentials;
    } else if (auth.errorKey == 'network_error') {
      errorMsg = l10n.networkErrorLogin;
    }

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            // Minimalist Corner Bar (Language + Theme)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  OutlinedButton(
                    onPressed: () => ref
                        .read(appPreferencesProvider.notifier)
                        .toggleLanguage(),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 36),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                    ),
                    child: Text(
                      prefs.isArabic ? 'English' : 'العربية',
                      style: const TextStyle(fontSize: 12.5),
                    ),
                  ),
                ],
              ),
            ),

            // Minimalist Centered Executive Login Form
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 380),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Center(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(14),
                              child: Image.asset(
                                'assets/images/app_logo.png',
                                width: 56,
                                height: 56,
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                          const SizedBox(height: 18),
                          Text(
                            l10n.appTitle,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 21,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.3,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            l10n.loginTitle,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13.5,
                              color: isDark
                                  ? AppColors.darkTextSecondary
                                  : AppColors.lightTextSecondary,
                            ),
                          ),
                          const SizedBox(height: 28),

                          // Crisp Surface Card
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(20),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  TextFormField(
                                    controller: _usernameCtrl,
                                    textInputAction: TextInputAction.next,
                                    decoration: InputDecoration(
                                      labelText: l10n.usernameLabel,
                                      prefixIcon: const Icon(
                                        Icons.person_outline_rounded,
                                        size: 20,
                                      ),
                                    ),
                                    validator: (v) =>
                                        (v == null || v.trim().isEmpty)
                                            ? l10n.fieldRequired
                                            : null,
                                  ),
                                  const SizedBox(height: 14),
                                  TextFormField(
                                    controller: _passwordCtrl,
                                    obscureText: _obscurePassword,
                                    textInputAction: TextInputAction.done,
                                    onFieldSubmitted: (_) => _submitLogin(),
                                    decoration: InputDecoration(
                                      labelText: l10n.passwordLabel,
                                      prefixIcon: const Icon(
                                        Icons.lock_outline_rounded,
                                        size: 20,
                                      ),
                                      suffixIcon: IconButton(
                                        icon: Icon(
                                          _obscurePassword
                                              ? Icons.visibility_outlined
                                              : Icons.visibility_off_outlined,
                                          size: 19,
                                        ),
                                        onPressed: () => setState(
                                          () => _obscurePassword =
                                              !_obscurePassword,
                                        ),
                                      ),
                                    ),
                                    validator: (v) => (v == null || v.isEmpty)
                                        ? l10n.fieldRequired
                                        : null,
                                  ),
                                  if (errorMsg != null) ...[
                                    const SizedBox(height: 14),
                                    Container(
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: AppColors.dangerBg,
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(
                                          color: AppColors.danger
                                              .withValues(alpha: 0.3),
                                        ),
                                      ),
                                      child: Text(
                                        errorMsg,
                                        style: const TextStyle(
                                          color: AppColors.dangerText,
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: 18),
                                  FilledButton(
                                    onPressed:
                                        auth.isLoading ? null : _submitLogin,
                                    child: auth.isLoading
                                        ? const SizedBox(
                                            width: 18,
                                            height: 18,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: Colors.white,
                                            ),
                                          )
                                        : Text(l10n.signInButton),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),

            // Discreet Server Settings / Scan QR Footer Link
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: TextButton.icon(
                onPressed: _openServerSettingsSheet,
                icon: Icon(
                  Icons.tune_rounded,
                  size: 16,
                  color: isDark
                      ? AppColors.darkTextSecondary
                      : AppColors.lightTextSecondary,
                ),
                label: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${l10n.serverSettings} / ${l10n.scanQrSetup}',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: isDark
                            ? AppColors.darkTextSecondary
                            : AppColors.lightTextSecondary,
                      ),
                    ),
                    const SizedBox(width: 8),
                    StatusPill(
                      label: switch (conn.mode) {
                        ConnectionMode.lan => l10n.connLan,
                        ConnectionMode.remote => l10n.connRemote,
                        ConnectionMode.checking => l10n.connChecking,
                        ConnectionMode.offline => l10n.connOffline,
                      },
                      color: switch (conn.mode) {
                        ConnectionMode.lan => AppColors.success,
                        ConnectionMode.remote => AppColors.primaryBlue,
                        ConnectionMode.checking => AppColors.muted,
                        ConnectionMode.offline => AppColors.warning,
                      },
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ServerSettingsBottomSheet extends ConsumerStatefulWidget {
  const _ServerSettingsBottomSheet();

  @override
  ConsumerState<_ServerSettingsBottomSheet> createState() =>
      _ServerSettingsBottomSheetState();
}

class _ServerSettingsBottomSheetState
    extends ConsumerState<_ServerSettingsBottomSheet> {
  late final TextEditingController _lanCtrl;
  late final TextEditingController _remoteCtrl;
  bool _testingPing = false;
  DualPingReport? _pingReport;

  @override
  void initState() {
    super.initState();
    final conn = ref.read(connectionManagerProvider);
    _lanCtrl = TextEditingController(text: conn.lanUrl);
    _remoteCtrl = TextEditingController(text: conn.remoteUrl);
  }

  @override
  void dispose() {
    _lanCtrl.dispose();
    _remoteCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveAndPing() async {
    setState(() => _testingPing = true);
    await ref.read(connectionManagerProvider.notifier).updateUrls(
          lanUrl: _lanCtrl.text,
          remoteUrl: _remoteCtrl.text,
          reProbe: false,
        );
    final report = await ref
        .read(connectionManagerProvider.notifier)
        .runDualPingDiagnostics();
    if (mounted) {
      setState(() {
        _pingReport = report;
        _testingPing = false;
      });
    }
  }

  Future<void> _scanQr() async {
    final l10n = AppLocalizations.of(context)!;
    final res = await Navigator.of(context).push<ScannedServerConfig>(
      MaterialPageRoute(builder: (_) => const QrScannerScreen()),
    );
    if (res != null && mounted) {
      setState(() {
        if (res.lanUrl.isNotEmpty) _lanCtrl.text = res.lanUrl;
        if (res.remoteUrl.isNotEmpty) _remoteCtrl.text = res.remoteUrl;
      });
      await _saveAndPing();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.qrAppliedSuccess)),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        16,
        20,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.muted.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              l10n.serverSettings,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _lanCtrl,
              keyboardType: TextInputType.url,
              decoration: InputDecoration(
                labelText: l10n.lanUrlLabel,
                prefixIcon: const Icon(Icons.wifi_rounded, size: 19),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _remoteCtrl,
              keyboardType: TextInputType.url,
              decoration: InputDecoration(
                labelText: l10n.remoteUrlLabel,
                prefixIcon: const Icon(Icons.public_rounded, size: 19),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _testingPing ? null : _saveAndPing,
                    icon: _testingPing
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.speed_rounded, size: 18),
                    label: Text(l10n.testConnections),
                  ),
                ),
                const SizedBox(width: 10),
                OutlinedButton.icon(
                  onPressed: _scanQr,
                  icon: const Icon(Icons.qr_code_scanner_rounded, size: 18),
                  label: Text(l10n.scanQrSetup),
                ),
              ],
            ),
            if (_pingReport != null) ...[
              const SizedBox(height: 12),
              _PingLine(title: l10n.connLan, result: _pingReport!.lan),
              const SizedBox(height: 6),
              _PingLine(title: l10n.connRemote, result: _pingReport!.remote),
            ],
          ],
        ),
      ),
    );
  }
}

class _PingLine extends StatelessWidget {
  const _PingLine({required this.title, required this.result});

  final String title;
  final EndpointPingResult result;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final color = result.reachable ? AppColors.success : AppColors.danger;
    final label = result.url.isEmpty
        ? l10n.notConfigured
        : (result.reachable
            ? l10n.reachableMs(result.latencyMs ?? 0)
            : l10n.unreachable);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
        StatusPill(label: label, color: color),
      ],
    );
  }
}
