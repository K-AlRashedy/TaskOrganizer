import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../core/models/domain_models.dart';
import '../../core/network/api_client.dart';

class ReportsRepository {
  ReportsRepository(this._ref);

  final Ref _ref;

  ApiClient get _api => _ref.read(apiClientProvider);

  Future<DailySummaryReportModel> fetchDailySummary({
    required String dateStr,
    required String lang,
  }) async {
    final resp = await _api.dio.get<Map<String, dynamic>>(
      '/reports/daily-summary/',
      queryParameters: {'date': dateStr, 'lang': lang},
    );
    return DailySummaryReportModel.fromJson(resp.data!);
  }

  Future<File> downloadDailySummaryPdf({
    required String dateStr,
    required String lang,
  }) async {
    final tempDir = await getTemporaryDirectory();
    final filename = 'daily-summary-$dateStr-$lang.pdf';
    final outFile = File(p.join(tempDir.path, filename));

    final resp = await _api.dio.get<List<int>>(
      '/reports/daily-summary/pdf/',
      queryParameters: {'date': dateStr, 'lang': lang},
      options: Options(responseType: ResponseType.bytes),
    );
    await outFile.writeAsBytes(resp.data ?? [], flush: true);
    return outFile;
  }

  Future<({bool sent, String detail})> sendToTelegram({
    required String dateStr,
    required String lang,
  }) async {
    final resp = await _api.dio.post<Map<String, dynamic>>(
      '/reports/daily-summary/send-telegram/',
      data: {'date': dateStr, 'lang': lang},
    );
    final data = resp.data ?? {};
    return (
      sent: data['sent'] as bool? ?? false,
      detail: (data['detail'] ?? '').toString(),
    );
  }

  Future<Map<String, String>> fetchSetupQrPayload() async {
    final resp = await _api.dio.get<Map<String, dynamic>>('/setup/qr-payload/');
    final data = resp.data ?? {};
    return {
      'lan_url': (data['lan_url'] ?? '').toString(),
      'remote_url': (data['remote_url'] ?? '').toString(),
      'factory_name': (data['factory_name'] ?? '').toString(),
    };
  }
}

final reportsRepositoryProvider = Provider<ReportsRepository>((ref) {
  return ReportsRepository(ref);
});
