import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/generated/app_localizations.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/shimmer_skeleton.dart';
import '../../core/widgets/ui_kit.dart';
import '../auth/auth_provider.dart';
import 'documents_models.dart';
import 'documents_provider.dart';

Color qaColorForStatus(String status) {
  switch (status) {
    case 'APPROVED':
      return AppColors.success;
    case 'REJECTED':
    case 'CHANGES_REQUESTED':
      return AppColors.danger;
    case 'SUPERSEDED':
      return Colors.blueGrey;
    default:
      return AppColors.primaryBlue;
  }
}

String qaLabelForStatus(AppLocalizations l10n, String status) {
  switch (status) {
    case 'APPROVED':
      return l10n.qaApproved;
    case 'REJECTED':
    case 'CHANGES_REQUESTED':
      return l10n.qaChangesRequested;
    case 'SUPERSEDED':
      return l10n.qaSuperseded;
    default:
      return l10n.qaPendingReview;
  }
}

IconData iconForDocType(String docType) {
  switch (docType) {
    case 'SOLIDWORKS_3D':
    case 'MODEL_3D_NEUTRAL':
      return Icons.view_in_ar_rounded;
    case 'SOLIDWORKS_DRAWING':
    case 'AUTOCAD_2D':
      return Icons.architecture_rounded;
    case 'PDF_SPEC':
      return Icons.picture_as_pdf_rounded;
    case 'IMAGE':
      return Icons.image_rounded;
    default:
      return Icons.insert_drive_file_rounded;
  }
}

class ProjectDocumentsTab extends ConsumerWidget {
  const ProjectDocumentsTab({
    super.key,
    required this.projectId,
    this.compactBottom = false,
  });

  final int projectId;
  final bool compactBottom;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final user = ref.watch(authProvider).user;
    final docsAsync = ref.watch(projectDocumentsProvider(projectId));
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final canUpload = user?.canUploadDocuments ?? false;

    return docsAsync.when(
      loading: () => const ShimmerSkeletonList(itemCount: 4),
      error: (_, __) => Padding(
        padding: const EdgeInsets.all(20),
        child: EmptyStateView(
          icon: Icons.cloud_off_rounded,
          title: l10n.errorGeneric,
          accent: AppColors.danger,
          actionLabel: l10n.retry,
          onAction: () => ref.invalidate(projectDocumentsProvider(projectId)),
        ),
      ),
      data: (docs) {
        return RefreshIndicator(
          color: AppColors.primaryBlue,
          onRefresh: () =>
              ref.refresh(projectDocumentsProvider(projectId).future),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final isTabletGrid = constraints.maxWidth >= 680;
              return ListView(
                padding: EdgeInsets.fromLTRB(
                  16,
                  16,
                  16,
                  compactBottom ? 28 : 96,
                ),
                children: [
                  if (canUpload) ...[
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${l10n.tabDocuments} (${docs.length})',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textPrimary(isDark),
                            ),
                          ),
                        ),
                        FilledButton.icon(
                          onPressed: () =>
                              _showUploadDocumentSheet(context, ref),
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(0, 40),
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                          ),
                          icon: const Icon(Icons.upload_file_rounded, size: 18),
                          label: Text(l10n.docNew),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                  ],
                  if (docs.isEmpty)
                    EmptyStateView(
                      icon: Icons.view_in_ar_rounded,
                      title: l10n.docEmptyTitle,
                      subtitle: l10n.docEmptySub,
                      actionLabel: canUpload ? l10n.docNew : null,
                      onAction: canUpload
                          ? () => _showUploadDocumentSheet(context, ref)
                          : null,
                    )
                  else if (isTabletGrid)
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: docs.length,
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 12,
                        mainAxisExtent: 176,
                      ),
                      itemBuilder: (ctx, i) => _DocumentCard(
                        doc: docs[i],
                        onTap: () => context.push(
                          '/projects/$projectId/documents/${docs[i].id}',
                        ),
                      ),
                    )
                  else
                    Column(
                      children: [
                        for (var i = 0; i < docs.length; i++) ...[
                          _DocumentCard(
                            doc: docs[i],
                            onTap: () => context.push(
                              '/projects/$projectId/documents/${docs[i].id}',
                            ),
                          ),
                          if (i < docs.length - 1) const SizedBox(height: 10),
                        ],
                      ],
                    ),
                ],
              );
            },
          ),
        );
      },
    );
  }

  Future<void> _showUploadDocumentSheet(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final created = await showModalBottomSheet<ProjectDocumentModel>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: 560),
      builder: (ctx) => _UploadDocumentSheet(projectId: projectId),
    );
    if (created != null && context.mounted) {
      ref.invalidate(projectDocumentsProvider(projectId));
      context.push('/projects/$projectId/documents/${created.id}');
    }
  }
}

class _DocumentCard extends StatelessWidget {
  const _DocumentCard({required this.doc, required this.onTap});

  final ProjectDocumentModel doc;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = AppColors.textSecondary(isDark);
    final qaColor = qaColorForStatus(doc.currentStatus);
    final qaPalette = AppColors.pillPalette(qaColor, isDark: isDark);
    final iconPalette =
        AppColors.pillPalette(AppColors.primaryBlue, isDark: isDark);
    final ver = doc.latestVersion;

    return AppCard(
      onTap: onTap,
      startAccentColor: qaColor,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: iconPalette.bg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  iconForDocType(doc.docType),
                  color: iconPalette.text,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2.5,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.subtle(isDark),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: AppColors.border(isDark)),
                      ),
                      child: Text(
                        doc.docCode,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary(isDark),
                          fontFeatures: AppTheme.tabularNums,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2.5,
                      ),
                      decoration: BoxDecoration(
                        color: iconPalette.bg,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        'v${doc.latestVersionNumber}',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: iconPalette.text,
                          fontFeatures: AppTheme.tabularNums,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: qaPalette.bg,
                  borderRadius: BorderRadius.circular(99),
                  border: Border.all(color: qaColor.withValues(alpha: 0.28)),
                ),
                child: Text(
                  qaLabelForStatus(l10n, doc.currentStatus),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: qaPalette.text,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            doc.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary(isDark),
            ),
          ),
          const Spacer(),
          const SizedBox(height: 8),
          Row(
            children: [
              if (ver != null)
                Expanded(
                  child: Text(
                    ver.originalFilename,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: muted,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                )
              else
                const Spacer(),
              if (doc.openChangeRequestsCount > 0) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.danger.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    '${doc.openChangeRequestsCount}',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: AppColors.danger,
                    ),
                  ),
                ),
              ],
              const SizedBox(width: 8),
              Icon(
                Icons.open_in_new_rounded,
                size: 16,
                color: AppColors.primaryBlue,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _UploadDocumentSheet extends ConsumerStatefulWidget {
  const _UploadDocumentSheet({required this.projectId});

  final int projectId;

  @override
  ConsumerState<_UploadDocumentSheet> createState() =>
      _UploadDocumentSheetState();
}

class _UploadDocumentSheetState extends ConsumerState<_UploadDocumentSheet> {
  final _titleCtrl = TextEditingController();
  final _codeCtrl = TextEditingController();
  final _summaryCtrl = TextEditingController();
  String? _filePath;
  String? _fileName;
  bool _uploading = false;
  double _progress = 0;
  String? _error;

  @override
  void dispose() {
    _titleCtrl.dispose();
    _codeCtrl.dispose();
    _summaryCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickFile() async {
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
    if (res == null || res.files.isEmpty) return;
    final f = res.files.first;
    if (f.path == null) return;
    setState(() {
      _filePath = f.path;
      _fileName = f.name;
      if (_titleCtrl.text.trim().isEmpty) {
        _titleCtrl.text = f.name.replaceFirst(RegExp(r'\.[^.]+$'), '');
      }
      _error = null;
    });
  }

  Future<void> _submit() async {
    if (_filePath == null || _fileName == null || _titleCtrl.text.trim().isEmpty) {
      return;
    }
    setState(() {
      _uploading = true;
      _progress = 0;
      _error = null;
    });
    try {
      final created = await ref
          .read(documentsRepositoryProvider)
          .createDocument(
            projectId: widget.projectId,
            title: _titleCtrl.text,
            docCode: _codeCtrl.text,
            changeSummary: _summaryCtrl.text,
            filePath: _filePath!,
            fileName: _fileName!,
            onProgress: (sent, total) {
              if (total > 0 && mounted) {
                setState(() => _progress = sent / total);
              }
            },
          );
      if (mounted) Navigator.of(context).pop(created);
    } catch (e) {
      if (mounted) {
        setState(() {
          _uploading = false;
          _error = e.toString();
        });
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
            const SizedBox(height: 14),
            Text(
              l10n.docNew,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 14),
            if (_error != null) ...[
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.danger.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  _error!,
                  style: const TextStyle(
                    color: AppColors.danger,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(height: 10),
            ],
            OutlinedButton.icon(
              onPressed: _uploading ? null : _pickFile,
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: const Icon(Icons.attach_file_rounded),
              label: Text(
                _fileName ?? l10n.docPickFile,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.warning.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                l10n.docPackAndGoHint,
                style: TextStyle(
                  fontSize: 11.5,
                  color: isDark ? Colors.amber.shade200 : Colors.amber.shade900,
                ),
              ),
            ),
            const SizedBox(height: 12),
            LabeledField(
              label: l10n.docTitle,
              child: TextField(
                controller: _titleCtrl,
                enabled: !_uploading,
              ),
            ),
            const SizedBox(height: 10),
            LabeledField(
              label: l10n.docCode,
              child: TextField(
                controller: _codeCtrl,
                enabled: !_uploading,
              ),
            ),
            const SizedBox(height: 10),
            LabeledField(
              label: l10n.docChangeSummary,
              child: TextField(
                controller: _summaryCtrl,
                enabled: !_uploading,
                maxLines: 2,
              ),
            ),
            if (_uploading) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: Text(l10n.docUploading)),
                  Text('${(_progress * 100).round()}%'),
                ],
              ),
              const SizedBox(height: 6),
              LinearProgressIndicator(value: _progress),
            ],
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _uploading
                        ? null
                        : () => Navigator.of(context).pop(),
                    child: Text(l10n.cancel),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: FilledButton(
                    onPressed: _uploading || _filePath == null ? null : _submit,
                    child: Text(l10n.docNew),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
