import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/app_preferences.dart';
import '../../core/config/connection_manager.dart';
import '../../core/l10n/generated/app_localizations.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/connection_status_pill.dart';
import '../../core/widgets/responsive_layout.dart';
import '../../core/widgets/ui_kit.dart';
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
    final muted = AppColors.textSecondary(isDark);

    String? errorMsg;
    if (auth.errorKey == 'invalid_credentials') {
      errorMsg = l10n.invalidCredentials;
    } else if (auth.errorKey == 'network_error') {
      errorMsg = l10n.networkErrorLogin;
    }

    final isWideLogin = AppBreakpoints.useTwoColumnContent(context);

    final formColumn = Column(
      children: [
        // Minimal Corner Bar: Instant AR/EN Switch + Dark/Light Toggle
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
          child: Row(
            children: [
              const Spacer(),
              _PillControlButton(
                onTap: () => ref
                    .read(appPreferencesProvider.notifier)
                    .toggleLanguage(),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.translate_rounded,
                      size: 15,
                      color: AppColors.primaryBlue,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      prefs.isArabic ? 'English' : 'العربية',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary(isDark),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _PillControlButton(
                onTap: () => ref
                    .read(appPreferencesProvider.notifier)
                    .setThemeMode(isDark ? ThemeMode.light : ThemeMode.dark),
                child: Icon(
                  isDark
                      ? Icons.light_mode_rounded
                      : Icons.dark_mode_rounded,
                  size: 17,
                  color: isDark ? AppColors.warning : muted,
                ),
              ),
            ],
          ),
        ),

        // Centered Executive Login Area
        Expanded(
          child: Center(
            child: SingleChildScrollView(
              padding:
                  const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (!isWideLogin) ...[
                        // Modern Centered Brand Emblem (Mobile)
                        Center(
                          child: Container(
                            width: 72,
                            height: 72,
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: AppColors.surface(isDark),
                              borderRadius: BorderRadius.circular(22),
                              border: Border.all(
                                color: AppColors.primaryBlue
                                    .withValues(alpha: 0.22),
                                width: 1.5,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: AppColors.primaryBlue.withValues(
                                    alpha: isDark ? 0.22 : 0.12,
                                  ),
                                  blurRadius: 24,
                                  offset: const Offset(0, 8),
                                ),
                              ],
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(17),
                              child: Image.asset(
                                'assets/images/app_logo.png',
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 18),
                        Text(
                          l10n.appTitle,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.4,
                            color: AppColors.textPrimary(isDark),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          l10n.loginSubtitle,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13,
                            height: 1.4,
                            color: muted,
                          ),
                        ),
                        const SizedBox(height: 26),
                      ],

                      // Crisp Surface Form Card (0 elevation, 1px hairline border)
                      AppCard(
                        padding: EdgeInsets.all(isWideLogin ? 28 : 22),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              l10n.loginTitle,
                              style: TextStyle(
                                fontSize: isWideLogin ? 20 : 16,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.3,
                                color: AppColors.textPrimary(isDark),
                              ),
                            ),
                            if (isWideLogin) ...[
                              const SizedBox(height: 5),
                              Text(
                                l10n.loginSubtitle,
                                style: TextStyle(fontSize: 13, color: muted),
                              ),
                            ],
                            const SizedBox(height: 18),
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
                                    () =>
                                        _obscurePassword = !_obscurePassword,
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
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 11,
                                ),
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? AppColors.danger
                                          .withValues(alpha: 0.14)
                                      : AppColors.dangerBg,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: AppColors.danger
                                        .withValues(alpha: 0.35),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.error_outline_rounded,
                                      size: 17,
                                      color: AppColors.danger,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        errorMsg,
                                        style: TextStyle(
                                          color: isDark
                                              ? const Color(0xFFFB7185)
                                              : AppColors.dangerText,
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                            const SizedBox(height: 22),
                            SizedBox(
                              height: 52,
                              child: FilledButton(
                                onPressed:
                                    auth.isLoading ? null : _submitLogin,
                                child: auth.isLoading
                                    ? const SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2.2,
                                          color: Colors.white,
                                        ),
                                      )
                                    : Text(l10n.signInButton),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),

        // Discreet Bottom Server Settings & QR Scan Pill
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 18),
          child: InkWell(
            borderRadius: BorderRadius.circular(999),
            onTap: _openServerSettingsSheet,
            child: Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              decoration: BoxDecoration(
                color: AppColors.surface(isDark),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: AppColors.border(isDark)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.qr_code_scanner_rounded,
                    size: 16,
                    color: AppColors.primaryBlue,
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      '${l10n.serverSettings} & ${l10n.scanQrSetup}',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: muted,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  StatusPill(
                    compact: true,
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
        ),
      ],
    );

    return Scaffold(
      backgroundColor: AppColors.canvas(isDark),
      body: isWideLogin
          ? Row(
              children: [
                // Executive Split Brand Showcase Panel (Tablet / Wide Screen)
                Expanded(
                  flex: 5,
                  child: Container(
                    color: const Color(0xFF0F172A),
                    child: SafeArea(
                      child: LayoutBuilder(
                        builder: (context, constraints) => SingleChildScrollView(
                          padding: const EdgeInsets.all(36),
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              minHeight: (constraints.maxHeight - 72)
                                  .clamp(0.0, double.infinity),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  children: [
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(14),
                                      child: Image.asset(
                                        'assets/images/app_logo.png',
                                        width: 48,
                                        height: 48,
                                        fit: BoxFit.cover,
                                      ),
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            l10n.appTitle,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 17,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                          Text(
                                            l10n.appSubtitle,
                                            style: const TextStyle(
                                              color: Color(0xFF94A3B8),
                                              fontSize: 12.5,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 28),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 6,
                                        ),
                                        decoration: BoxDecoration(
                                          color: AppColors.primaryBlue
                                              .withValues(alpha: 0.16),
                                          borderRadius:
                                              BorderRadius.circular(999),
                                          border: Border.all(
                                            color: AppColors.primaryBlue
                                                .withValues(alpha: 0.35),
                                          ),
                                        ),
                                        child: const Text(
                                          'Enterprise Industrial SaaS',
                                          style: TextStyle(
                                            color: Color(0xFF93C5FD),
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 18),
                                      Text(
                                        l10n.appTitle,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 28,
                                          fontWeight: FontWeight.w800,
                                          height: 1.2,
                                          letterSpacing: -0.5,
                                        ),
                                      ),
                                      const SizedBox(height: 12),
                                      Text(
                                        l10n.loginSubtitle,
                                        style: const TextStyle(
                                          color: Color(0xFF94A3B8),
                                          fontSize: 14,
                                          height: 1.5,
                                        ),
                                      ),
                                      const SizedBox(height: 24),
                                      _LoginFeatureRow(
                                        icon: Icons.camera_alt_rounded,
                                        color: AppColors.success,
                                        text: l10n.attachPhotosTitle,
                                      ),
                                      const SizedBox(height: 10),
                                      _LoginFeatureRow(
                                        icon: Icons.wifi_tethering_rounded,
                                        color: AppColors.info,
                                        text:
                                            '${l10n.connLan} + ${l10n.connRemote} Auto-Failover',
                                      ),
                                      const SizedBox(height: 10),
                                      _LoginFeatureRow(
                                        icon: Icons.assessment_rounded,
                                        color: AppColors.warning,
                                        text: l10n.reportsTitle,
                                      ),
                                    ],
                                  ),
                                ),
                                const Text(
                                  'v1.0 Enterprise • LAN & Tailscale Ready',
                                  style: TextStyle(
                                    color: Color(0xFF64748B),
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  flex: 6,
                  child: SafeArea(child: formColumn),
                ),
              ],
            )
          : SafeArea(child: formColumn),
    );
  }
}

class _LoginFeatureRow extends StatelessWidget {
  const _LoginFeatureRow({
    required this.icon,
    required this.color,
    required this.text,
  });

  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 17, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                color: Color(0xFFE2E8F0),
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PillControlButton extends StatelessWidget {
  const _PillControlButton({required this.onTap, required this.child});

  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: AppColors.surface(isDark),
      shape: StadiumBorder(
        side: BorderSide(color: AppColors.border(isDark)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: child,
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
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        14,
        20,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SheetHandle(),
            const SizedBox(height: 18),
            Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: AppColors.pillPalette(
                      AppColors.primaryBlue,
                      isDark: isDark,
                    ).bg,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: const Icon(
                    Icons.dns_rounded,
                    size: 19,
                    color: AppColors.primaryBlue,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.serverSettings,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        l10n.loginSubtitle,
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary(isDark),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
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
            const SizedBox(height: 16),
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
              const SizedBox(height: 14),
              AppCard(
                padding: const EdgeInsets.all(14),
                backgroundColor: AppColors.canvas(isDark),
                child: Column(
                  children: [
                    _PingLine(title: l10n.connLan, result: _pingReport!.lan),
                    const Divider(height: 18),
                    _PingLine(
                      title: l10n.connRemote,
                      result: _pingReport!.remote,
                    ),
                  ],
                ),
              ),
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
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
        ),
        StatusPill(label: label, color: color, compact: true),
      ],
    );
  }
}
