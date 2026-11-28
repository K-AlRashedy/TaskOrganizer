import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:share_plus/share_plus.dart';

import '../../core/config/app_preferences.dart';
import '../../core/config/connection_manager.dart';
import '../../core/l10n/generated/app_localizations.dart';
import '../../core/models/domain_models.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/connection_status_pill.dart';
import '../../core/widgets/responsive_layout.dart';
import '../../core/widgets/shimmer_skeleton.dart';
import '../../core/widgets/ui_kit.dart';
import '../auth/auth_provider.dart';
import 'reports_provider.dart';

class ReportsScreen extends ConsumerStatefulWidget {
  const ReportsScreen({super.key});

  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends ConsumerState<ReportsScreen> {
  DateTime _selectedDate = DateTime.now();
  String _reportLang = 'ar';
  DailySummaryReportModel? _summary;
  bool _loading = false;
  bool _exportingPdf = false;
  bool _sendingTelegram = false;

  String get _dateStr => DateFormat('yyyy-MM-dd').format(_selectedDate);

  @override
  void initState() {
    super.initState();
    _reportLang = ref.read(appPreferencesProvider).locale.languageCode;
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadSummary());
  }

  Future<void> _loadSummary() async {
    final user = ref.read(authProvider).user;
    final conn = ref.read(connectionManagerProvider);
    if (user == null || !user.canAccessReports || !conn.isOnline) return;

    setState(() => _loading = true);
    try {
      final res = await ref.read(reportsRepositoryProvider).fetchDailySummary(
            dateStr: _dateStr,
            lang: _reportLang,
          );
      if (mounted) setState(() => _summary = res);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context)!.errorGeneric)),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2024),
      lastDate: DateTime(2035),
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
      await _loadSummary();
    }
  }

  Future<void> _copyForWhatsApp() async {
    if (_summary == null) return;
    await Clipboard.setData(ClipboardData(text: _summary!.formattedText));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context)!.copiedToClipboard),
        ),
      );
    }
  }

  Future<void> _shareText() async {
    if (_summary == null) return;
    await Share.share(_summary!.formattedText);
  }

  Future<void> _downloadAndSharePdf() async {
    setState(() => _exportingPdf = true);
    try {
      final file =
          await ref.read(reportsRepositoryProvider).downloadDailySummaryPdf(
                dateStr: _dateStr,
                lang: _reportLang,
              );
      await Share.shareXFiles(
        [XFile(file.path, mimeType: 'application/pdf')],
        subject: 'Daily Summary $_dateStr',
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context)!.errorGeneric)),
        );
      }
    } finally {
      if (mounted) setState(() => _exportingPdf = false);
    }
  }

  Future<void> _sendTelegram() async {
    final l10n = AppLocalizations.of(context)!;
    setState(() => _sendingTelegram = true);
    try {
      final res = await ref.read(reportsRepositoryProvider).sendToTelegram(
            dateStr: _dateStr,
            lang: _reportLang,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              res.sent
                  ? l10n.telegramSentSuccess
                  : (res.detail.isNotEmpty
                      ? res.detail
                      : l10n.telegramNotConfigured),
            ),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.errorGeneric)),
        );
      }
    } finally {
      if (mounted) setState(() => _sendingTelegram = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final user = ref.watch(authProvider).user;
    final conn = ref.watch(connectionManagerProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final isTabletOrWider = AppBreakpoints.isTabletOrWider(context);
    final isWideContent = AppBreakpoints.useTwoColumnContent(context);

    if (user != null && !user.canAccessReports) {
      return Scaffold(
        appBar: AppBar(
          title: Text(l10n.reportsTitle),
          actions: [ConnectionStatusPill(showAvatar: !isTabletOrWider)],
        ),
        body: Padding(
          padding: const EdgeInsets.all(20),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: EmptyStateView(
                icon: Icons.lock_outline_rounded,
                title: l10n.reportsAccessDenied,
                accent: AppColors.primaryBlue,
              ),
            ),
          ),
        ),
      );
    }

    final controlsCard = AppCard(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              onTap: _pickDate,
              borderRadius: BorderRadius.circular(12),
              child: Container(
                height: 44,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: AppColors.subtle(isDark),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border(isDark)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.calendar_today_rounded,
                      size: 16,
                      color: AppColors.primaryBlue,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      _dateStr,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        fontFeatures: AppTheme.tabularNums,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: AppColors.subtle(isDark),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border(isDark)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _LangPill(
                  label: 'العربية',
                  active: _reportLang == 'ar',
                  onTap: () {
                    setState(() => _reportLang = 'ar');
                    _loadSummary();
                  },
                ),
                const SizedBox(width: 4),
                _LangPill(
                  label: 'EN',
                  active: _reportLang == 'en',
                  onTap: () {
                    setState(() => _reportLang = 'en');
                    _loadSummary();
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );

    final actionTilesGrid = GridView(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        mainAxisExtent: 54,
      ),
      children: [
        _ReportActionButton(
          icon: Icons.copy_rounded,
          label: l10n.copyWhatsApp,
          accent: AppColors.primaryBlue,
          primary: true,
          onTap: _copyForWhatsApp,
        ),
        _ReportActionButton(
          icon: Icons.share_rounded,
          label: l10n.shareSummary,
          accent: AppColors.success,
          onTap: _shareText,
        ),
        _ReportActionButton(
          icon: Icons.picture_as_pdf_rounded,
          label: l10n.downloadSharePdf,
          accent: AppColors.danger,
          loading: _exportingPdf,
          onTap: _exportingPdf ? null : _downloadAndSharePdf,
        ),
        _ReportActionButton(
          icon: Icons.send_rounded,
          label: l10n.sendToTelegram,
          accent: AppColors.info,
          loading: _sendingTelegram,
          onTap: _sendingTelegram ? null : _sendTelegram,
        ),
      ],
    );

    Widget previewPanel() {
      if (!conn.isOnline) {
        return EmptyStateView(
          icon: Icons.cloud_off_rounded,
          title: l10n.reportsOfflineNotice,
          accent: AppColors.warning,
        );
      }
      if (_loading) {
        return const ShimmerSkeletonList(itemCount: 3, padding: EdgeInsets.zero);
      }
      if (_summary == null) {
        return const SizedBox.shrink();
      }
      return AppCard(
        padding: EdgeInsets.all(isWideContent ? 22 : 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: AppColors.pillPalette(
                      AppColors.primaryBlue,
                      isDark: isDark,
                    ).bg,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: const Icon(
                    Icons.article_outlined,
                    size: 17,
                    color: AppColors.primaryBlue,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    l10n.actionDailySummary,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                StatusPill(
                  compact: true,
                  label: _dateStr,
                  color: AppColors.primaryBlue,
                ),
              ],
            ),
            const Divider(height: 24),
            Directionality(
              textDirection:
                  _reportLang == 'ar' ? TextDirection.rtl : TextDirection.ltr,
              child: SelectableText(
                _summary!.formattedText,
                style: const TextStyle(
                  fontSize: 13.5,
                  height: 1.7,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.reportsTitle),
        actions: [ConnectionStatusPill(showAvatar: !isTabletOrWider)],
      ),
      body: RefreshIndicator(
        color: AppColors.primaryBlue,
        onRefresh: _loadSummary,
        child: ListView(
          padding: AppBreakpoints.pagePadding(
            context,
            bottomMobile: 36,
            bottomWide: 36,
          ),
          children: [
            AdaptiveContainer(
              maxWidth: isWideContent ? 1320 : 720,
              child: isWideContent
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Start Column: Report Date, Language & 2x2 Export Actions
                        Expanded(
                          flex: 5,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              controlsCard,
                              if (conn.isOnline &&
                                  !_loading &&
                                  _summary != null) ...[
                                const SizedBox(height: 16),
                                actionTilesGrid,
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(width: 20),
                        // End Column: Executive Daily Report Document Sheet
                        Expanded(
                          flex: 7,
                          child: previewPanel(),
                        ),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        controlsCard,
                        const SizedBox(height: 16),
                        if (conn.isOnline && !_loading && _summary != null) ...[
                          actionTilesGrid,
                          const SizedBox(height: 18),
                        ],
                        previewPanel(),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LangPill extends StatelessWidget {
  const _LangPill({
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: active ? AppColors.primaryBlue : Colors.transparent,
      borderRadius: BorderRadius.circular(9),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: active ? Colors.white : AppColors.textSecondary(isDark),
            ),
          ),
        ),
      ),
    );
  }
}

class _ReportActionButton extends StatelessWidget {
  const _ReportActionButton({
    required this.icon,
    required this.label,
    required this.accent,
    required this.onTap,
    this.primary = false,
    this.loading = false,
  });

  final IconData icon;
  final String label;
  final Color accent;
  final VoidCallback? onTap;
  final bool primary;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = AppColors.pillPalette(accent, isDark: isDark);

    return AppCard(
      onTap: onTap,
      borderRadius: 14,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      backgroundColor: primary ? AppColors.primaryBlue : AppColors.surface(isDark),
      borderColor: primary ? AppColors.primaryBlue : AppColors.border(isDark),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (loading)
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: primary ? Colors.white : accent,
              ),
            )
          else
            Icon(
              icon,
              size: 18,
              color: primary ? Colors.white : palette.text,
            ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: primary ? Colors.white : AppColors.textPrimary(isDark),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
