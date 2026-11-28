import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/app_preferences.dart';
import '../../core/config/connection_manager.dart';
import '../../core/l10n/generated/app_localizations.dart';
import '../../core/theme/app_theme.dart';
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
  late final TextEditingController _lanCtrl;
  late final TextEditingController _remoteCtrl;

  bool _obscurePassword = true;
  bool _serverExpanded = false;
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
    _usernameCtrl.dispose();
    _passwordCtrl.dispose();
    _lanCtrl.dispose();
    _remoteCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitLogin() async {
    if (!_formKey.currentState!.validate()) return;
    await ref.read(authProvider.notifier).login(
          username: _usernameCtrl.text,
          password: _passwordCtrl.text,
        );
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
        _serverExpanded = true;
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
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Top language quick toggle
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: OutlinedButton.icon(
                      onPressed: () => ref
                          .read(appPreferencesProvider.notifier)
                          .toggleLanguage(),
                      icon: const Icon(Icons.translate_rounded, size: 18),
                      label: Text(prefs.isArabic ? 'English' : 'العربية'),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 38),
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Modern Blue Hero Header
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [AppColors.primaryBlue, AppColors.skyBlue],
                        begin: AlignmentDirectional.topStart,
                        end: AlignmentDirectional.bottomEnd,
                      ),
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Icon(
                            Icons.precision_manufacturing_rounded,
                            color: Colors.white,
                            size: 30,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          l10n.appTitle,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          l10n.loginSubtitle,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.88),
                            fontSize: 13.5,
                          ),
                        ),
                        const SizedBox(height: 12),
                        _ConnectionChipInline(mode: conn.mode),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Login Form Card
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              l10n.loginTitle,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleLarge
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 16),
                            TextFormField(
                              controller: _usernameCtrl,
                              textInputAction: TextInputAction.next,
                              decoration: InputDecoration(
                                labelText: l10n.usernameLabel,
                                prefixIcon:
                                    const Icon(Icons.person_outline_rounded),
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
                                prefixIcon:
                                    const Icon(Icons.lock_outline_rounded),
                                suffixIcon: IconButton(
                                  icon: Icon(
                                    _obscurePassword
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined,
                                  ),
                                  onPressed: () => setState(
                                    () => _obscurePassword = !_obscurePassword,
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
                                  color: AppColors.danger.withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color:
                                        AppColors.danger.withValues(alpha: 0.35),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.error_outline_rounded,
                                      color: AppColors.danger,
                                      size: 20,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        errorMsg,
                                        style: const TextStyle(
                                          color: AppColors.danger,
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                            const SizedBox(height: 20),
                            FilledButton.icon(
                              onPressed: auth.isLoading ? null : _submitLogin,
                              icon: auth.isLoading
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Icon(Icons.login_rounded),
                              label: Text(
                                auth.isLoading
                                    ? l10n.signingIn
                                    : l10n.signInButton,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Expandable Dual-URL Server Settings + Live Ping + QR Scanner
                  Card(
                    clipBehavior: Clip.antiAlias,
                    child: ExpansionTile(
                      initiallyExpanded: _serverExpanded,
                      onExpansionChanged: (v) =>
                          setState(() => _serverExpanded = v),
                      leading: Icon(
                        Icons.dns_rounded,
                        color: isDark
                            ? AppColors.darkPrimary
                            : AppColors.primaryBlue,
                      ),
                      title: Text(
                        l10n.serverSettings,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      childrenPadding:
                          const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      children: [
                        TextField(
                          controller: _lanCtrl,
                          keyboardType: TextInputType.url,
                          decoration: InputDecoration(
                            labelText: l10n.lanUrlLabel,
                            hintText: 'http://192.168.1.50:8000',
                            prefixIcon: const Icon(Icons.wifi_rounded),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _remoteCtrl,
                          keyboardType: TextInputType.url,
                          decoration: InputDecoration(
                            labelText: l10n.remoteUrlLabel,
                            hintText: 'https://factory-server.tailxxxx.ts.net',
                            prefixIcon: const Icon(Icons.public_rounded),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: FilledButton.tonalIcon(
                                onPressed: _testingPing ? null : _saveAndPing,
                                icon: _testingPing
                                    ? const SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                            strokeWidth: 2),
                                      )
                                    : const Icon(Icons.speed_rounded, size: 18),
                                label: Text(l10n.testConnections),
                              ),
                            ),
                            const SizedBox(width: 10),
                            OutlinedButton.icon(
                              onPressed: _scanQr,
                              icon: const Icon(Icons.qr_code_scanner_rounded,
                                  size: 18),
                              label: Text(l10n.scanQrSetup),
                            ),
                          ],
                        ),
                        if (_pingReport != null) ...[
                          const SizedBox(height: 12),
                          _PingStatusRow(
                            title: l10n.connLan,
                            result: _pingReport!.lan,
                          ),
                          const SizedBox(height: 6),
                          _PingStatusRow(
                            title: l10n.connRemote,
                            result: _pingReport!.remote,
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ConnectionChipInline extends StatelessWidget {
  const _ConnectionChipInline({required this.mode});

  final ConnectionMode mode;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final (icon, text) = switch (mode) {
      ConnectionMode.lan => (Icons.wifi_rounded, l10n.connLan),
      ConnectionMode.remote => (Icons.public_rounded, l10n.connRemote),
      ConnectionMode.checking => (Icons.sync_rounded, l10n.connChecking),
      ConnectionMode.offline => (Icons.cloud_off_rounded, l10n.connOffline),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white, size: 14),
          const SizedBox(width: 6),
          Text(
            text,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _PingStatusRow extends StatelessWidget {
  const _PingStatusRow({
    required this.title,
    required this.result,
  });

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

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Row(
        children: [
          Icon(
            result.reachable
                ? Icons.check_circle_rounded
                : Icons.cancel_rounded,
            color: color,
            size: 18,
          ),
          const SizedBox(width: 8),
          Text(
            '$title: ',
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
          ),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
