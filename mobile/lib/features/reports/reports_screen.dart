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

    if (user != null && !user.canAccessReports) {
      return Scaffold(
        appBar: AppBar(
          title: Text(l10n.reportsTitle),
          actions: const [ConnectionStatusPill()],
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.lock_outline_rounded,
                  size: 52,
                  color: AppColors.primaryBlue,
                ),
                const SizedBox(height: 12),
                Text(
                  l10n.reportsAccessDenied,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.reportsTitle),
        actions: const [ConnectionStatusPill()],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          // Controls Card (Date + Report Language)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _pickDate,
                          icon: const Icon(Icons.calendar_today_rounded,
                              size: 18),
                          label: Text(_dateStr),
                        ),
                      ),
                      const SizedBox(width: 10),
                      SegmentedButton<String>(
                        segments: const [
                          ButtonSegment(value: 'ar', label: Text('العربية')),
                          ButtonSegment(value: 'en', label: Text('EN')),
                        ],
                        selected: {_reportLang},
                        onSelectionChanged: (sel) {
                          setState(() => _reportLang = sel.first);
                          _loadSummary();
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          if (!conn.isOnline)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    const Icon(
                      Icons.cloud_off_rounded,
                      size: 44,
                      color: AppColors.warning,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      l10n.reportsOfflineNotice,
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            )
          else if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_summary != null) ...[
            // 1-Tap Action Buttons Grid
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 2.75,
              children: [
                FilledButton.icon(
                  onPressed: _copyForWhatsApp,
                  icon: const Icon(Icons.copy_rounded, size: 18),
                  label: Text(
                    l10n.copyWhatsApp,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                FilledButton.tonalIcon(
                  onPressed: _shareText,
                  icon: const Icon(Icons.share_rounded, size: 18),
                  label: Text(
                    l10n.shareSummary,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: _exportingPdf ? null : _downloadAndSharePdf,
                  icon: _exportingPdf
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.picture_as_pdf_rounded, size: 18),
                  label: Text(
                    l10n.downloadSharePdf,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: _sendingTelegram ? null : _sendTelegram,
                  icon: _sendingTelegram
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.send_rounded, size: 18),
                  label: Text(
                    l10n.sendToTelegram,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Formatted Report Preview Card
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Directionality(
                  textDirection: _reportLang == 'ar'
                      ? TextDirection.rtl
                      : TextDirection.ltr,
                  child: SelectableText(
                    _summary!.formattedText,
                    style: const TextStyle(fontSize: 14, height: 1.6),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
