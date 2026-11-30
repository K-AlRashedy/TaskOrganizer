import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';

import '../../core/config/app_constants.dart';
import '../../core/l10n/generated/app_localizations.dart';
import '../../core/l10n/l10n_helpers.dart';
import '../../core/models/domain_models.dart';
import '../../core/sync/photo_compressor.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/connection_status_pill.dart';
import '../../core/widgets/responsive_layout.dart';
import '../../core/widgets/shimmer_skeleton.dart';
import '../../core/widgets/ui_kit.dart';
import '../projects/projects_provider.dart';
import 'burst_camera_screen.dart';

class UpdateComposerScreen extends ConsumerStatefulWidget {
  const UpdateComposerScreen({
    super.key,
    this.initialProjectId,
    this.initialTaskId,
  });

  final int? initialProjectId;
  final int? initialTaskId;

  @override
  ConsumerState<UpdateComposerScreen> createState() =>
      _UpdateComposerScreenState();
}

class _UpdateComposerScreenState extends ConsumerState<UpdateComposerScreen> {
  final _formKey = GlobalKey<FormState>();
  final _locationCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _picker = ImagePicker();
  static const _uuid = Uuid();

  int? _selectedProjectId;
  int? _selectedTaskId;
  String _updateType = 'PROGRESS';
  final List<StagedPhotoInput> _photos = [];
  bool _compressing = false;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _selectedProjectId = widget.initialProjectId;
    _selectedTaskId = widget.initialTaskId;
  }

  @override
  void dispose() {
    _locationCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _stageSingleFile(String rawPath) async {
    try {
      final res = await PhotoCompressor.compressToWebP(rawPath);
      _photos.add(
        StagedPhotoInput(
          clientUuid: _uuid.v4(),
          filePath: res.filePath,
          originalBytes: res.originalBytes,
          compressedBytes: res.compressedBytes,
        ),
      );
    } catch (_) {
      final file = File(rawPath);
      final size = await file.length();
      _photos.add(
        StagedPhotoInput(
          clientUuid: _uuid.v4(),
          filePath: rawPath,
          originalBytes: size,
          compressedBytes: size,
        ),
      );
    }
  }

  Future<void> _pickPhoto(ImageSource source) async {
    if (source == ImageSource.camera) {
      final paths = await Navigator.of(context).push<List<String>>(
        MaterialPageRoute(builder: (_) => const BurstCameraScreen()),
      );
      if (paths == null || paths.isEmpty || !mounted) return;
      setState(() => _compressing = true);
      try {
        for (final path in paths) {
          await _stageSingleFile(path);
        }
        if (mounted) setState(() {});
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(AppLocalizations.of(context)!.errorGeneric)),
          );
        }
      } finally {
        if (mounted) setState(() => _compressing = false);
      }
      return;
    }

    setState(() => _compressing = true);
    try {
      final pickedList = await _picker.pickMultiImage();
      for (final xf in pickedList) {
        await _stageSingleFile(xf.path);
      }
      if (mounted) setState(() {});
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context)!.errorGeneric)),
        );
      }
    } finally {
      if (mounted) setState(() => _compressing = false);
    }
  }

  Future<void> _submit(
    List<ProjectModel> projects,
    List<TaskModel> tasks,
  ) async {
    if (!_formKey.currentState!.validate()) return;
    final project =
        projects.where((p) => p.id == _selectedProjectId).firstOrNull;
    if (project == null) return;

    final task = tasks.where((t) => t.id == _selectedTaskId).firstOrNull;
    final l10n = AppLocalizations.of(context)!;

    setState(() => _submitting = true);
    try {
      final online =
          await ref.read(projectsRepositoryProvider).submitProjectUpdate(
                project: project,
                taskId: task != null && task.id > 0 ? task.id : null,
                taskTitle: task?.title,
                updateType: _updateType,
                description: _descCtrl.text,
                locationNote: _locationCtrl.text,
                photos: _photos,
              );
      ref.invalidate(dashboardSummaryProvider);
      ref.invalidate(projectDetailProvider(project.id));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              online ? l10n.updatePublishedOnline : l10n.updateQueuedOffline,
            ),
          ),
        );
        Navigator.of(context).pop(true);
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final projectsAsync = ref.watch(projectsListProvider);
    final tasksAsync = _selectedProjectId != null
        ? ref.watch(projectDetailProvider(_selectedProjectId!))
        : null;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.composerTitle),
        actions: const [ConnectionStatusPill(showAvatar: false)],
      ),
      body: projectsAsync.when(
        loading: () => const ShimmerSkeletonList(itemCount: 3),
        error: (_, __) => Padding(
          padding: const EdgeInsets.all(20),
          child: EmptyStateView(
            icon: Icons.error_outline_rounded,
            title: l10n.errorGeneric,
            accent: AppColors.danger,
          ),
        ),
        data: (projects) {
          if (_selectedProjectId == null && projects.isNotEmpty) {
            _selectedProjectId = projects.first.id;
          }
          final tasks = tasksAsync?.valueOrNull?.tasks ?? const <TaskModel>[];

          final isWideContent = AppBreakpoints.useTwoColumnContent(context);

          final projectTaskCard = AppCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                LabeledField(
                  label: l10n.selectProjectLabel,
                  child: DropdownButtonFormField<int>(
                    initialValue:
                        projects.any((p) => p.id == _selectedProjectId)
                            ? _selectedProjectId
                            : null,
                    isExpanded: true,
                    hint: Text(l10n.noProjectsFound),
                    decoration: const InputDecoration(
                      prefixIcon: Icon(
                        Icons.folder_outlined,
                        size: 19,
                      ),
                    ),
                    items: projects
                        .map((p) => DropdownMenuItem<int>(
                              value: p.id,
                              child: Text(
                                '[${p.code}] ${p.title}',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ))
                        .toList(),
                    onChanged: (v) => setState(() {
                      _selectedProjectId = v;
                      _selectedTaskId = null;
                    }),
                    validator: (v) => v == null ? l10n.fieldRequired : null,
                  ),
                ),
                const SizedBox(height: 14),
                LabeledField(
                  label: l10n.selectTaskOptionalLabel,
                  child: DropdownButtonFormField<int?>(
                    initialValue: tasks.any((t) => t.id == _selectedTaskId)
                        ? _selectedTaskId
                        : null,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      prefixIcon: Icon(
                        Icons.checklist_rounded,
                        size: 19,
                      ),
                    ),
                    items: [
                      DropdownMenuItem<int?>(
                        value: null,
                        child: Text(l10n.noTaskSelected),
                      ),
                      ...tasks.map((t) => DropdownMenuItem<int?>(
                            value: t.id,
                            child: Text(
                              t.title,
                              overflow: TextOverflow.ellipsis,
                            ),
                          )),
                    ],
                    onChanged: (v) => setState(() => _selectedTaskId = v),
                  ),
                ),
              ],
            ),
          );

          final detailsCard = AppCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  l10n.updateTypeLabel,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13.5,
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(5),
                  decoration: BoxDecoration(
                    color: AppColors.canvas(isDark),
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(color: AppColors.border(isDark)),
                  ),
                  child: Column(
                    children: [
                      for (var r = 0; r < 2; r++) ...[
                        if (r > 0) const SizedBox(height: 5),
                        Row(
                          children: [
                            for (var c = 0; c < 3; c++) ...[
                              if (c > 0) const SizedBox(width: 5),
                              Expanded(
                                child: Builder(
                                  builder: (context) {
                                    final type =
                                        AppConstants.updateTypes[r * 3 + c];
                                    final selected = _updateType == type;
                                    final color =
                                        AppColors.forUpdateType(type);
                                    return Material(
                                      color: selected
                                          ? color
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(9),
                                      clipBehavior: Clip.antiAlias,
                                      child: InkWell(
                                        onTap: () => setState(
                                          () => _updateType = type,
                                        ),
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 9,
                                          ),
                                          child: Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              Container(
                                                width: 6,
                                                height: 6,
                                                decoration: BoxDecoration(
                                                  color: selected
                                                      ? Colors.white
                                                      : color,
                                                  shape: BoxShape.circle,
                                                ),
                                              ),
                                              const SizedBox(width: 5),
                                              Flexible(
                                                child: Text(
                                                  L10nLabels.updateType(
                                                    l10n,
                                                    type,
                                                  ),
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontSize: 11.5,
                                                    fontWeight: FontWeight.w700,
                                                    color: selected
                                                        ? Colors.white
                                                        : AppColors
                                                            .textSecondary(
                                                            isDark,
                                                          ),
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                LabeledField(
                  label: l10n.locationNoteLabel,
                  child: TextFormField(
                    controller: _locationCtrl,
                    decoration: InputDecoration(
                      hintText: l10n.locationNoteHint,
                      prefixIcon: const Icon(
                        Icons.place_outlined,
                        size: 19,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                LabeledField(
                  label: l10n.descriptionLabel,
                  child: TextFormField(
                    controller: _descCtrl,
                    maxLines: isWideContent ? 6 : 4,
                    decoration: InputDecoration(
                      hintText: l10n.descriptionHint,
                    ),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? l10n.fieldRequired
                        : null,
                  ),
                ),
              ],
            ),
          );

          final photosCard = AppCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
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
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.photo_camera_back_rounded,
                        size: 17,
                        color: AppColors.primaryBlue,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        l10n.attachPhotosTitle,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14.5,
                        ),
                      ),
                    ),
                    if (_compressing)
                      const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _compressing
                            ? null
                            : () => _pickPhoto(ImageSource.camera),
                        icon: const Icon(
                          Icons.camera_alt_rounded,
                          size: 18,
                          color: AppColors.primaryBlue,
                        ),
                        label: Text(l10n.cameraButton),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _compressing
                            ? null
                            : () => _pickPhoto(ImageSource.gallery),
                        icon: const Icon(
                          Icons.photo_library_rounded,
                          size: 18,
                          color: AppColors.indigo,
                        ),
                        label: Text(l10n.galleryButton),
                      ),
                    ),
                  ],
                ),
                if (_photos.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  ..._photos.asMap().entries.map((entry) {
                    final idx = entry.key;
                    final ph = entry.value;
                    return Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(11),
                      decoration: BoxDecoration(
                        color: AppColors.canvas(isDark),
                        borderRadius: BorderRadius.circular(13),
                        border: Border.all(
                          color: AppColors.border(isDark),
                        ),
                      ),
                      child: Column(
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: Image.file(
                                  File(ph.filePath),
                                  width: 68,
                                  height: 68,
                                  fit: BoxFit.cover,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    StatusPill(
                                      compact: true,
                                      label: l10n.compressionSavings(
                                        CompressedPhotoResult.formatBytes(
                                          ph.originalBytes,
                                        ),
                                        CompressedPhotoResult.formatBytes(
                                          ph.compressedBytes,
                                        ),
                                      ),
                                      color: AppColors.success,
                                      icon: Icons.compress_rounded,
                                    ),
                                    const SizedBox(height: 8),
                                    DropdownButtonFormField<String>(
                                      initialValue: ph.photoTag,
                                      isDense: true,
                                      decoration: InputDecoration(
                                        labelText: l10n.photoTagLabel,
                                        contentPadding:
                                            const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 8,
                                        ),
                                      ),
                                      items: AppConstants.photoTags
                                          .map((t) => DropdownMenuItem(
                                                value: t,
                                                child: Text(
                                                  L10nLabels.photoTag(l10n, t),
                                                ),
                                              ))
                                          .toList(),
                                      onChanged: (v) => setState(
                                        () => ph.photoTag = v!,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                onPressed: () => setState(
                                  () => _photos.removeAt(idx),
                                ),
                                icon: const Icon(
                                  Icons.delete_outline_rounded,
                                  color: AppColors.danger,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          TextField(
                            onChanged: (v) => ph.caption = v,
                            decoration: InputDecoration(
                              hintText: l10n.photoCaptionHint,
                              isDense: true,
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ],
            ),
          );

          final submitButton = SizedBox(
            height: 52,
            child: FilledButton.icon(
              onPressed: _submitting ? null : () => _submit(projects, tasks),
              icon: _submitting
                  ? const SizedBox(
                      width: 19,
                      height: 19,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.cloud_upload_rounded, size: 20),
              label: Text(
                _submitting ? l10n.savingUpdate : l10n.submitUpdateButton,
              ),
            ),
          );

          return Form(
            key: _formKey,
            child: ListView(
              padding: AppBreakpoints.pagePadding(
                context,
                bottomMobile: 36,
                bottomWide: 40,
              ),
              children: [
                AdaptiveContainer(
                  maxWidth: isWideContent ? 1180 : 720,
                  child: isWideContent
                      ? Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              flex: 6,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  projectTaskCard,
                                  const SizedBox(height: 14),
                                  detailsCard,
                                ],
                              ),
                            ),
                            const SizedBox(width: 20),
                            Expanded(
                              flex: 5,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  photosCard,
                                  const SizedBox(height: 18),
                                  submitButton,
                                ],
                              ),
                            ),
                          ],
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            projectTaskCard,
                            const SizedBox(height: 14),
                            detailsCard,
                            const SizedBox(height: 14),
                            photosCard,
                            const SizedBox(height: 20),
                            submitButton,
                          ],
                        ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
