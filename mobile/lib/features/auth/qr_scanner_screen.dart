import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../core/l10n/generated/app_localizations.dart';
import '../../core/theme/app_theme.dart';

class ScannedServerConfig {
  const ScannedServerConfig({
    required this.lanUrl,
    required this.remoteUrl,
  });

  final String lanUrl;
  final String remoteUrl;

  /// Resilient parser supporting:
  /// 1. Standard JSON payload (`{"lan_url": "...", "remote_url": "..."}`) even with UTF-8 BOM
  /// 2. Alternate JSON keys (`lan`, `remote`, `lanUrl`, `remoteUrl`)
  /// 3. Direct URL QR codes (`https://...ts.net` -> remoteUrl, `http://10.x...` -> lanUrl)
  /// 4. URL query params (`?lan_url=...&remote_url=...`)
  static ScannedServerConfig? tryParse(String rawInput) {
    // Strip UTF-8 BOM (\uFEFF) that browser qrcode.min.js prepends on non-ASCII payloads!
    final cleaned = rawInput
        .replaceAll('\uFEFF', '')
        .replaceAll('\u0000', '')
        .trim();
    if (cleaned.isEmpty) return null;

    // 1. JSON payload (tolerant of leading garbage before '{')
    final jsonStart = cleaned.indexOf('{');
    final jsonEnd = cleaned.lastIndexOf('}');
    if (jsonStart >= 0 && jsonEnd > jsonStart) {
      try {
        final decoded = jsonDecode(cleaned.substring(jsonStart, jsonEnd + 1));
        if (decoded is Map) {
          final lan = (decoded['lan_url'] ??
                  decoded['lanUrl'] ??
                  decoded['lan'] ??
                  '')
              .toString()
              .trim();
          final remote = (decoded['remote_url'] ??
                  decoded['remoteUrl'] ??
                  decoded['remote'] ??
                  '')
              .toString()
              .trim();
          if (lan.isNotEmpty || remote.isNotEmpty) {
            return ScannedServerConfig(lanUrl: lan, remoteUrl: remote);
          }
        }
      } catch (_) {}
    }

    // 2. Plain HTTP/HTTPS URL or query-param provisioning link
    if (cleaned.startsWith('http://') || cleaned.startsWith('https://')) {
      final uri = Uri.tryParse(cleaned);
      if (uri != null) {
        final qLan = (uri.queryParameters['lan_url'] ??
                uri.queryParameters['lan'] ??
                '')
            .trim();
        final qRemote = (uri.queryParameters['remote_url'] ??
                uri.queryParameters['remote'] ??
                '')
            .trim();
        if (qLan.isNotEmpty || qRemote.isNotEmpty) {
          return ScannedServerConfig(lanUrl: qLan, remoteUrl: qRemote);
        }
        final host = uri.host.toLowerCase();
        final origin = uri.hasPort
            ? '${uri.scheme}://${uri.host}:${uri.port}'
            : '${uri.scheme}://${uri.host}';
        final isLocal = host.startsWith('10.') ||
            host.startsWith('192.168.') ||
            host.startsWith('172.') ||
            host == 'localhost' ||
            host == '127.0.0.1' ||
            host.endsWith('.local');
        return ScannedServerConfig(
          lanUrl: isLocal ? origin : '',
          remoteUrl: isLocal ? '' : origin,
        );
      }
    }

    return null;
  }
}

class QrScannerScreen extends StatefulWidget {
  const QrScannerScreen({super.key});

  @override
  State<QrScannerScreen> createState() => _QrScannerScreenState();
}

class _QrScannerScreenState extends State<QrScannerScreen> {
  final MobileScannerController _controller = MobileScannerController(
    detectionSpeed: DetectionSpeed.normal,
    formats: const [BarcodeFormat.qrCode],
    autoStart: true,
  );
  bool _handled = false;
  String? _scanFeedback;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_handled) return;
    for (final barcode in capture.barcodes) {
      final raw = barcode.rawValue;
      if (raw == null || raw.isEmpty) continue;
      final parsed = ScannedServerConfig.tryParse(raw);
      if (parsed != null) {
        _handled = true;
        try {
          await _controller.stop();
        } catch (_) {}
        if (mounted) {
          Navigator.of(context).pop(parsed);
        }
        return;
      } else if (mounted) {
        final isAr = Localizations.localeOf(context).languageCode == 'ar';
        setState(() {
          _scanFeedback = isAr
              ? 'رمز QR غير صالح لإعداد السيرفر — امسح رمز QR من لوحة التحكم'
              : 'Unrecognized QR code — scan the Server Setup QR from the Dashboard';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isAr = Localizations.localeOf(context).languageCode == 'ar';

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: Text(l10n.qrScanTitle),
        actions: [
          IconButton(
            tooltip: isAr ? 'تبديل الكاميرا' : 'Switch camera',
            icon: const Icon(Icons.cameraswitch_rounded),
            onPressed: _controller.switchCamera,
          ),
          IconButton(
            tooltip: isAr ? 'الفلاش' : 'Flash',
            icon: const Icon(Icons.flash_on_rounded),
            onPressed: _controller.toggleTorch,
          ),
        ],
      ),
      body: Stack(
        children: [
          MobileScanner(
            controller: _controller,
            onDetect: _onDetect,
            errorBuilder: (context, error, child) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.videocam_off_rounded,
                        color: Colors.white70,
                        size: 52,
                      ),
                      const SizedBox(height: 14),
                      Text(
                        isAr
                            ? 'تعذر فتح الكاميرا (${error.errorCode.name})\nتأكد من السماح بصلاحية الكاميرا للتطبيق.'
                            : 'Camera unavailable (${error.errorCode.name}).\nPlease allow Camera permission.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        onPressed: () => _controller.start(),
                        icon: const Icon(Icons.refresh_rounded, size: 18),
                        label: Text(l10n.retry),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
          IgnorePointer(
            child: Center(
              child: Container(
                width: 260,
                height: 260,
                decoration: BoxDecoration(
                  border: Border.all(color: AppColors.primaryBlue, width: 3.5),
                  borderRadius: BorderRadius.circular(24),
                ),
              ),
            ),
          ),
          Positioned(
            left: 20,
            right: 20,
            bottom: 36,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: (_scanFeedback != null
                        ? AppColors.danger
                        : AppColors.deepNavy)
                    .withValues(alpha: 0.9),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                _scanFeedback ?? l10n.qrScanHint,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
