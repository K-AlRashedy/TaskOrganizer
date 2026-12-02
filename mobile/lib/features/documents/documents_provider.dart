import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/config/connection_manager.dart';
import '../../core/network/api_client.dart';
import 'documents_models.dart';

class DocumentsRepository {
  DocumentsRepository(this._ref);

  final Ref _ref;

  ApiClient get _api => _ref.read(apiClientProvider);

  Future<List<ProjectDocumentModel>> fetchProjectDocuments(
    int projectId,
  ) async {
    final resp = await _api.dio.get<Map<String, dynamic>>(
      '/projects/$projectId/documents/',
    );
    final rawList = (resp.data?['results'] as List?) ?? const [];
    return rawList
        .whereType<Map<String, dynamic>>()
        .map(ProjectDocumentModel.fromJson)
        .toList();
  }

  Future<ProjectDocumentModel> fetchDocumentDetail(int docId) async {
    final resp = await _api.dio.get<Map<String, dynamic>>(
      '/documents/$docId/',
    );
    return ProjectDocumentModel.fromJson(resp.data ?? const {});
  }

  Future<ProjectDocumentModel> createDocument({
    required int projectId,
    required String title,
    required String filePath,
    required String fileName,
    String docCode = '',
    String description = '',
    String changeSummary = '',
    String mainFileName = '',
    void Function(int sent, int total)? onProgress,
  }) async {
    final form = FormData.fromMap({
      'title': title.trim(),
      'doc_code': docCode.trim(),
      'description': description.trim(),
      'change_summary': changeSummary.trim(),
      'main_file_name': mainFileName.trim(),
      'file': await MultipartFile.fromFile(filePath, filename: fileName),
    });
    final resp = await _api.dio.post<Map<String, dynamic>>(
      '/projects/$projectId/documents/',
      data: form,
      onSendProgress: onProgress,
      options: Options(receiveTimeout: const Duration(minutes: 5)),
    );
    return ProjectDocumentModel.fromJson(resp.data ?? const {});
  }

  Future<DocumentVersionModel> uploadNewVersion({
    required int docId,
    required String filePath,
    required String fileName,
    String changeSummary = '',
    String mainFileName = '',
    void Function(int sent, int total)? onProgress,
  }) async {
    final form = FormData.fromMap({
      'change_summary': changeSummary.trim(),
      'main_file_name': mainFileName.trim(),
      'file': await MultipartFile.fromFile(filePath, filename: fileName),
    });
    final resp = await _api.dio.post<Map<String, dynamic>>(
      '/documents/$docId/versions/',
      data: form,
      onSendProgress: onProgress,
      options: Options(receiveTimeout: const Duration(minutes: 5)),
    );
    return DocumentVersionModel.fromJson(resp.data ?? const {});
  }

  Future<DocumentViewerTicket> fetchViewerTicket(int docId) async {
    final resp = await _api.dio.post<Map<String, dynamic>>(
      '/documents/$docId/viewer-ticket/',
    );
    return DocumentViewerTicket.fromJson(resp.data ?? const {});
  }

  Future<DocumentVersionModel> reviewVersion({
    required int versionId,
    required String decision,
    required String note,
  }) async {
    final resp = await _api.dio.post<Map<String, dynamic>>(
      '/document-versions/$versionId/review/',
      data: {'decision': decision, 'note': note.trim()},
    );
    return DocumentVersionModel.fromJson(resp.data ?? const {});
  }

  Future<void> downloadAndShareOriginal(DocumentVersionModel ver) async {
    final tempDir = await getTemporaryDirectory();
    final safeName = ver.originalFilename.isNotEmpty
        ? ver.originalFilename
        : 'design_v${ver.versionNumber}.${ver.originalExt}';
    final outPath = '${tempDir.path}${Platform.pathSeparator}$safeName';
    final downloadPath = ver.downloadUrl.replaceFirst('/api/v1', '');
    await _api.dio.download(
      downloadPath,
      outPath,
      options: Options(receiveTimeout: const Duration(minutes: 5)),
    );
    await Share.shareXFiles([XFile(outPath)], text: safeName);
  }

  String buildEmbeddedViewerUrl(
    DocumentViewerTicket ticket, {
    int? versionNumber,
  }) {
    final base = _ref
        .read(connectionManagerProvider)
        .effectiveBaseUrl
        .replaceAll(RegExp(r'/+$'), '');
    final q = <String>[
      'embed=1',
      'ticket=${Uri.encodeComponent(ticket.ticket)}',
      if (versionNumber != null) 'v=$versionNumber',
    ].join('&');
    return '$base${ticket.viewerPath}?$q';
  }
}

final documentsRepositoryProvider = Provider<DocumentsRepository>((ref) {
  return DocumentsRepository(ref);
});

final projectDocumentsProvider = FutureProvider.family
    .autoDispose<List<ProjectDocumentModel>, int>((ref, projectId) async {
      return ref
          .read(documentsRepositoryProvider)
          .fetchProjectDocuments(projectId);
    });

final documentDetailProvider = FutureProvider.family
    .autoDispose<ProjectDocumentModel, int>((ref, docId) async {
      return ref.read(documentsRepositoryProvider).fetchDocumentDetail(docId);
    });
