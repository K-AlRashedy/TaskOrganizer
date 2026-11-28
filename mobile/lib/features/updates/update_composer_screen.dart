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
import '../projects/projects_provider.dart';

class UpdateComposerScreen extends ConsumerStatefulWidget {
  const UpdateComposerScreen({super.key, this.initialProjectId});

  final int? initialProjectId;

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
  }

  @override
  void dispose() {
    _locationCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto(ImageSource source) async {
    setState(() => _compressing = true);
    try {
      if (source == ImageSource.gallery) {
        final pickedList = await _picker.pickMultiImage();
        for (final xf in pickedList) {
          final res = await PhotoCompressor.compressToWebP(xf.path);
          _photos.add(
            StagedPhotoInput(
              clientUuid: _uuid.v4(),
              filePath: res.filePath,
              originalBytes: res.originalBytes,
              compressedBytes: res.compressedBytes,
            ),
          );
        }
      } else {
        final xf = await _picker.pickImage(source: ImageSource.camera);
        if (xf != null) {
          final res = await PhotoCompressor.compressToWebP(xf.path);
          _photos.add(
            StagedPhotoInput(
              clientUuid: _uuid.v4(),
              filePath: res.filePath,
              originalBytes: res.originalBytes,
              compressedBytes: res.compressedBytes,
            ),
          );
        }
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

  Future<void> _submit(List<ProjectModel> projects, List<TaskModel> tasks) async {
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

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.composerTitle),
        actions: const [ConnectionStatusPill()],
      ),
      body: projectsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => Center(child: Text(l10n.errorGeneric)),
        data: (projects) {
          if (_selectedProjectId == null && projects.isNotEmpty) {
            _selectedProjectId = projects.first.id;
          }
          final tasks = tasksAsync?.valueOrNull?.tasks ?? const <TaskModel>[];

          return Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
              children: [
                // Project Selector
                DropdownButtonFormField<int>(
                  initialValue: projects.any((p) => p.id == _selectedProjectId)
                      ? _selectedProjectId
                      : null,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: l10n.selectProjectLabel,
                    prefixIcon: const Icon(Icons.precision_manufacturing_rounded),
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
                const SizedBox(height: 12),

                // Optional Task Selector
                DropdownButtonFormField<int?>(
                  initialValue: tasks.any((t) => t.id == _selectedTaskId)
                      ? _selectedTaskId
                      : null,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: l10n.selectTaskOptionalLabel,
                    prefixIcon: const Icon(Icons.checklist_rounded),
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
                const SizedBox(height: 16),

                // Update Type Chips
                Text(
                  l10n.updateTypeLabel,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: AppConstants.updateTypes.map((type) {
                    final selected = _updateType == type;
                    final color = AppColors.forUpdateType(type);
                    return ChoiceChip(
                      selected: selected,
                      showCheckmark: false,
                      selectedColor: color,
                      label: Text(L10nLabels.updateType(l10n, type)),
                      labelStyle: TextStyle(
                        color: selected ? Colors.white : null,
                        fontWeight: FontWeight.w700,
                      ),
                      onSelected: (_) => setState(() => _updateType = type),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 16),

                // Exact Location Note
                TextFormField(
                  controller: _locationCtrl,
                  decoration: InputDecoration(
                    labelText: l10n.locationNoteLabel,
                    hintText: l10n.locationNoteHint,
                    prefixIcon: const Icon(Icons.place_outlined),
                  ),
                ),
                const SizedBox(height: 14),

                // Description
                TextFormField(
                  controller: _descCtrl,
                  maxLines: 4,
                  decoration: InputDecoration(
                    labelText: l10n.descriptionLabel,
                    hintText: l10n.descriptionHint,
                    alignLabelWithHint: true,
                  ),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? l10n.fieldRequired : null,
                ),
                const SizedBox(height: 20),

                // Multi-Photo WebP Capture Section
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.photo_camera_back_rounded,
                              color: AppColors.primaryBlue,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                l10n.attachPhotosTitle,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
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
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: FilledButton.tonalIcon(
                                onPressed: _compressing
                                    ? null
                                    : () => _pickPhoto(ImageSource.camera),
                                icon: const Icon(Icons.camera_alt_rounded),
                                label: Text(l10n.cameraButton),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: _compressing
                                    ? null
                                    : () => _pickPhoto(ImageSource.gallery),
                                icon: const Icon(Icons.photo_library_rounded),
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
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: AppColors.borderBlueLight,
                                ),
                              ),
                              child: Column(
                                children: [
                                  Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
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
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            StatusPill(
                                              label: l10n.compressionSavings(
                                                CompressedPhotoResult
                                                    .formatBytes(
                                                        ph.originalBytes),
                                                CompressedPhotoResult
                                                    .formatBytes(
                                                        ph.compressedBytes),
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
                                                          L10nLabels.photoTag(
                                                              l10n, t),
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
                  ),
                ),
                const SizedBox(height: 22),

                // Primary Submit Button
                FilledButton.icon(
                  onPressed:
                      _submitting ? null : () => _submit(projects, tasks),
                  icon: _submitting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.cloud_upload_rounded),
                  label: Text(
                    _submitting ? l10n.savingUpdate : l10n.submitUpdateButton,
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
