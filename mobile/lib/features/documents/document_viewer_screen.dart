import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../core/l10n/generated/app_localizations.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/shimmer_skeleton.dart';
import '../../core/widgets/ui_kit.dart';
import '../auth/auth_provider.dart';
import 'documents_models.dart';
import 'documents_provider.dart';
import 'project_documents_tab.dart';

class DocumentViewerScreen extends ConsumerStatefulWidget {
  const DocumentViewerScreen({
    super.key,
    required this.projectId,
    required this.documentId,
    this.initialVersion,
  });

  final int projectId;
  final int documentId;
  final int? initialVersion;

  @override
  ConsumerState<DocumentViewerScreen> createState() =>
      _DocumentViewerScreenState();
}

class _DocumentViewerScreenState extends ConsumerState<DocumentViewerScreen> {
  WebViewController? _webController;
  String? _loadedUrl;
  int? _selectedVersionNum;
  int _loadProgress = 0;
  bool _ticketLoading = false;
  String? _ticketError;
  bool _busyAction = false;

  @override
  void initState() {
    super.initState();
    _selectedVersionNum = widget.initialVersion;
    if (Platform.isAndroid || Platform.isIOS) {
      _webController = WebViewController()
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..setNavigationDelegate(
          NavigationDelegate(
            onProgress: (p) {
              if (mounted) setState(() => _loadProgress = p);
            },
          ),
        );
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadViewerUrl());
  }

  Future<void> _loadViewerUrl({int? versionOverride}) async {
    if (_webController == null) return;
    setState(() {
      _ticketLoading = true;
      _ticketError = null;
      if (versionOverride != null) _selectedVersionNum = versionOverride;
    });
    try {
      final repo = ref.read(documentsRepositoryProvider);
      final ticket = await repo.fetchViewerTicket(widget.documentId);
      final url = repo.buildEmbeddedViewerUrl(
        ticket,
        versionNumber: _selectedVersionNum,
      );
      _loadedUrl = url;
      await _webController!.loadRequest(Uri.parse(url));
    } catch (e) {
      if (mounted) setState(() => _ticketError = e.toString());
    } finally {
      if (mounted) setState(() => _ticketLoading = false);
    }
  }

  DocumentVersionModel? _pickVersion(ProjectDocumentModel doc) {
    if (doc.versions.isEmpty) return doc.latestVersion;
    if (_selectedVersionNum != null) {
      for (final v in doc.versions) {
        if (v.versionNumber == _selectedVersionNum) return v;
      }
    }
    return doc.versions.first;
  }

  Future<void> _downloadOriginal(DocumentVersionModel ver) async {
    setState(() => _busyAction = true);
    try {
      await ref.read(documentsRepositoryProvider).downloadAndShareOriginal(ver);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    } finally {
      if (mounted) setState(() => _busyAction = false);
    }
  }

  Future<void> _uploadNewVersion(ProjectDocumentModel doc) async {
    final res = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const [
        'sldprt',
        'sldasm',
        'slddrw',
        'dwg',
        'dxf',
        'step',
        'stp',
        'glb',
        'gltf',
        'stl',
        'pdf',
        'png',
        'jpg',
        'jpeg',
        'webp',
        'zip',
      ],
    );
    if (res == null || res.files.isEmpty || res.files.first.path == null) return;
    final picked = res.files.first;
    if (!mounted) return;
    final l10n = AppLocalizations.of(context)!;
    final summaryCtrl = TextEditingController();
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${l10n.docUploadVersion} (${picked.name})'),
        content: TextField(
          controller: summaryCtrl,
          maxLines: 3,
          decoration: InputDecoration(hintText: l10n.docChangeSummary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l10n.docUploadVersion),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    setState(() => _busyAction = true);
    try {
      final created = await ref.read(documentsRepositoryProvider).uploadNewVersion(
        docId: doc.id,
        filePath: picked.path!,
        fileName: picked.name,
        changeSummary: summaryCtrl.text,
      );
      ref.invalidate(documentDetailProvider(doc.id));
      ref.invalidate(projectDocumentsProvider(widget.projectId));
      await _loadViewerUrl(versionOverride: created.versionNumber);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    } finally {
      if (mounted) setState(() => _busyAction = false);
    }
  }

  Future<void> _reviewVersion(
    ProjectDocumentModel doc,
    DocumentVersionModel ver,
    String decision,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final noteCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          decision == 'APPROVE' ? l10n.qaApprove : l10n.qaRequestChanges,
        ),
        content: TextField(
          controller: noteCtrl,
          maxLines: 3,
          decoration: InputDecoration(hintText: l10n.qaDecisionNote),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: decision == 'APPROVE'
                  ? AppColors.success
                  : AppColors.danger,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(
              decision == 'APPROVE' ? l10n.qaApprove : l10n.qaRequestChanges,
            ),
          ),
        ],
      ),
    );
    if (ok != true) return;

    setState(() => _busyAction = true);
    try {
      await ref.read(documentsRepositoryProvider).reviewVersion(
        versionId: ver.id,
        decision: decision,
        note: noteCtrl.text,
      );
      ref.invalidate(documentDetailProvider(doc.id));
      ref.invalidate(projectDocumentsProvider(widget.projectId));
      await _loadViewerUrl(versionOverride: ver.versionNumber);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    } finally {
      if (mounted) setState(() => _busyAction = false);
    }
  }

  Future<void> _showVersionsSheet(
    ProjectDocumentModel doc,
    DocumentVersionModel? currentVer,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: 540),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SheetHandle(),
            const SizedBox(height: 12),
            Text(
              '${doc.docCode} — ${doc.title}',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 10),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: doc.versions.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (_, idx) {
                  final v = doc.versions[idx];
                  final selected = currentVer?.id == v.id;
                  final col = qaColorForStatus(v.qaStatus);
                  return AppCard(
                    onTap: () {
                      Navigator.of(ctx).pop();
                      _loadViewerUrl(versionOverride: v.versionNumber);
                    },
                    borderColor: selected ? AppColors.primaryBlue : null,
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        Text(
                          v.label,
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 15,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                v.originalFilename,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12.5,
                                ),
                              ),
                              if (v.changeSummary.isNotEmpty)
                                Text(
                                  v.changeSummary,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: AppColors.textSecondary(isDark),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          qaLabelForStatus(l10n, v.qaStatus),
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: col,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final user = ref.watch(authProvider).user;
    final docAsync = ref.watch(documentDetailProvider(widget.documentId));

    return docAsync.when(
      loading: () => Scaffold(
        appBar: AppBar(title: Text(l10n.docOpenStudio)),
        body: const ShimmerSkeletonList(itemCount: 3),
      ),
      error: (_, __) => Scaffold(
        appBar: AppBar(title: Text(l10n.docOpenStudio)),
        body: Padding(
          padding: const EdgeInsets.all(20),
          child: EmptyStateView(
            icon: Icons.cloud_off_rounded,
            title: l10n.errorGeneric,
            accent: AppColors.danger,
            actionLabel: l10n.retry,
            onAction: () =>
                ref.invalidate(documentDetailProvider(widget.documentId)),
          ),
        ),
      ),
      data: (doc) {
        final ver = _pickVersion(doc);
        final canReviewLatest =
            (user?.canReviewDocuments ?? false) &&
            ver != null &&
            ver.versionNumber == doc.latestVersionNumber &&
            ver.qaStatus == 'PENDING_REVIEW';

        return Scaffold(
          appBar: AppBar(
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${doc.docCode} ${ver?.label ?? ''}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  doc.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            actions: [
              if (doc.versions.isNotEmpty)
                IconButton(
                  tooltip: l10n.docOpenStudio,
                  onPressed: () => _showVersionsSheet(doc, ver),
                  icon: const Icon(Icons.history_rounded),
                ),
              if (ver != null)
                IconButton(
                  tooltip: l10n.docDownloadShare,
                  onPressed: _busyAction ? null : () => _downloadOriginal(ver),
                  icon: const Icon(Icons.download_rounded),
                ),
              if (user?.canUploadDocuments ?? false)
                IconButton(
                  tooltip: l10n.docUploadVersion,
                  onPressed: _busyAction ? null : () => _uploadNewVersion(doc),
                  icon: const Icon(Icons.upload_file_rounded),
                ),
              if (canReviewLatest) ...[
                IconButton(
                  tooltip: l10n.qaRequestChanges,
                  onPressed: _busyAction
                      ? null
                      : () => _reviewVersion(doc, ver, 'REJECT'),
                  icon: const Icon(
                    Icons.cancel_rounded,
                    color: AppColors.danger,
                  ),
                ),
                IconButton(
                  tooltip: l10n.qaApprove,
                  onPressed: _busyAction
                      ? null
                      : () => _reviewVersion(doc, ver, 'APPROVE'),
                  icon: const Icon(
                    Icons.check_circle_rounded,
                    color: AppColors.success,
                  ),
                ),
              ],
            ],
          ),
          body: Column(
            children: [
              if (_ticketLoading || (_loadProgress > 0 && _loadProgress < 100) || _busyAction)
                LinearProgressIndicator(
                  value: _ticketLoading || _busyAction
                      ? null
                      : _loadProgress / 100.0,
                  minHeight: 3,
                ),
              if (_ticketError != null)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: EmptyStateView(
                      icon: Icons.error_outline_rounded,
                      title: l10n.errorGeneric,
                      subtitle: _ticketError,
                      accent: AppColors.danger,
                      actionLabel: l10n.retry,
                      onAction: () => _loadViewerUrl(),
                    ),
                  ),
                )
              else if (_webController != null)
                Expanded(child: WebViewWidget(controller: _webController!))
              else
                Expanded(
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: EmptyStateView(
                        icon: Icons.view_in_ar_rounded,
                        title: l10n.docOpenStudio,
                        subtitle: _loadedUrl ?? doc.viewerUrl,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
