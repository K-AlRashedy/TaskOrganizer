import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/l10n/generated/app_localizations.dart';
import '../../core/models/domain_models.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/connection_status_pill.dart';
import '../../core/widgets/shimmer_skeleton.dart';
import '../../core/widgets/ui_kit.dart';
import '../auth/auth_provider.dart';
import '../projects/projects_provider.dart';

class SideTasksScreen extends ConsumerStatefulWidget {
  const SideTasksScreen({super.key});

  @override
  ConsumerState<SideTasksScreen> createState() => _SideTasksScreenState();
}

class _SideTasksScreenState extends ConsumerState<SideTasksScreen> {
  String _filter = 'ALL'; // ALL | OPEN | DONE

  Future<void> _openCreateDialog() async {
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final l10n = AppLocalizations.of(context)!;
    final titleCtrl = TextEditingController();
    final sourceCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final happenedCtrl = TextEditingController();
    String priority = 'MEDIUM';
    final selectedAssignees = <int>{};
    final users = await ref.read(teamUsersProvider.future);

    if (!mounted) return;
    final created = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(
            18,
            14,
            18,
            MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Center(child: SheetHandle()),
                const SizedBox(height: 12),
                Text(
                  isAr ? 'مهمة جانبية جديدة' : 'New Side Task',
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: titleCtrl,
                  decoration: InputDecoration(
                    labelText: isAr ? 'عنوان المهمة *' : 'Task Title *',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: sourceCtrl,
                  decoration: InputDecoration(
                    labelText: isAr
                        ? 'مصدر التاسك (مين اللي قال عليها)'
                        : 'Task Source (Requested By)',
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: priority,
                  decoration: InputDecoration(
                    labelText: isAr ? 'الأولوية' : 'Priority',
                  ),
                  items: [
                    DropdownMenuItem(value: 'LOW', child: Text(isAr ? 'منخفضة' : 'Low')),
                    DropdownMenuItem(value: 'MEDIUM', child: Text(isAr ? 'متوسطة' : 'Medium')),
                    DropdownMenuItem(value: 'HIGH', child: Text(isAr ? 'عالية' : 'High')),
                    DropdownMenuItem(value: 'URGENT', child: Text(isAr ? 'عاجلة' : 'Urgent')),
                  ],
                  onChanged: (v) => setSheet(() => priority = v ?? 'MEDIUM'),
                ),
                const SizedBox(height: 10),
                Text(
                  isAr ? 'المكلف بالتنفيذ' : 'Assign To',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: users.map((u) {
                    final sel = selectedAssignees.contains(u.id);
                    return FilterChip(
                      label: Text(u.displayName),
                      selected: sel,
                      onSelected: (v) => setSheet(() {
                        if (v) {
                          selectedAssignees.add(u.id);
                        } else {
                          selectedAssignees.remove(u.id);
                        }
                      }),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: descCtrl,
                  maxLines: 2,
                  decoration: InputDecoration(
                    labelText: isAr ? 'التفاصيل / المطلوب' : 'Description',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: happenedCtrl,
                  maxLines: 2,
                  decoration: InputDecoration(
                    labelText: isAr
                        ? 'إيه اللي حصل / الإجراء المتخذ'
                        : 'What Happened',
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () async {
                    if (titleCtrl.text.trim().isEmpty) return;
                    await ref.read(projectsRepositoryProvider).createSideTask(
                          title: titleCtrl.text,
                          source: sourceCtrl.text,
                          description: descCtrl.text,
                          whatHappened: happenedCtrl.text,
                          priority: priority,
                          assignedToIds: selectedAssignees.toList(),
                        );
                    if (ctx.mounted) Navigator.pop(ctx, true);
                  },
                  child: Text(l10n.save),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (created == true) {
      ref.invalidate(sideTasksProvider);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final user = ref.watch(authProvider).user;
    final sideTasksAsync = ref.watch(sideTasksProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(isAr ? 'المهام الجانبية' : 'Side Tasks'),
        actions: const [ConnectionStatusPill(showAvatar: false)],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openCreateDialog,
        icon: const Icon(Icons.add_rounded),
        label: Text(isAr ? 'مهمة جانبية' : 'New Side Task'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
            child: Row(
              children: [
                for (final item in [
                  ('ALL', isAr ? 'الكل' : 'All'),
                  ('OPEN', isAr ? 'المفتوحة' : 'Open'),
                  ('DONE', isAr ? 'المنجزة' : 'Done'),
                ])
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: ChoiceChip(
                        label: Center(child: Text(item.$2)),
                        selected: _filter == item.$1,
                        onSelected: (_) => setState(() => _filter = item.$1),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: sideTasksAsync.when(
              loading: () => const ShimmerSkeletonList(itemCount: 4),
              error: (_, __) => Center(
                child: EmptyStateView(
                  icon: Icons.error_outline_rounded,
                  title: l10n.errorGeneric,
                  accent: AppColors.danger,
                ),
              ),
              data: (all) {
                final items = all.where((s) {
                  if (_filter == 'OPEN') return !s.isDone && s.status != 'CANCELLED';
                  if (_filter == 'DONE') return s.isDone;
                  return true;
                }).toList();

                if (items.isEmpty) {
                  return RefreshIndicator(
                    onRefresh: () async => ref.invalidate(sideTasksProvider),
                    child: ListView(
                      padding: const EdgeInsets.all(24),
                      children: [
                        const SizedBox(height: 40),
                        EmptyStateView(
                          icon: Icons.bolt_rounded,
                          title: isAr
                              ? 'لا توجد مهام جانبية حتى الآن'
                              : 'No side tasks yet',
                        ),
                      ],
                    ),
                  );
                }

                return RefreshIndicator(
                  onRefresh: () async => ref.invalidate(sideTasksProvider),
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                    itemCount: items.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (context, idx) => _SideTaskCard(
                      task: items[idx],
                      isAr: isAr,
                      isDark: isDark,
                      currentUser: user,
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _SideTaskCard extends ConsumerStatefulWidget {
  const _SideTaskCard({
    required this.task,
    required this.isAr,
    required this.isDark,
    required this.currentUser,
  });

  final SideTaskModel task;
  final bool isAr;
  final bool isDark;
  final UserModel? currentUser;

  @override
  ConsumerState<_SideTaskCard> createState() => _SideTaskCardState();
}

class _SideTaskCardState extends ConsumerState<_SideTaskCard> {
  final _followupCtrl = TextEditingController();
  final _picker = ImagePicker();
  final List<String> _pickedPaths = [];
  bool _sending = false;
  bool _expanded = false;

  @override
  void dispose() {
    _followupCtrl.dispose();
    super.dispose();
  }

  Future<void> _sendFollowup() async {
    final text = _followupCtrl.text.trim();
    if (text.isEmpty) return;
    setState(() => _sending = true);
    try {
      await ref.read(projectsRepositoryProvider).addSideTaskFollowup(
            sideTaskId: widget.task.id,
            body: text,
            photoPaths: _pickedPaths,
          );
      _followupCtrl.clear();
      _pickedPaths.clear();
      ref.invalidate(sideTasksProvider);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final st = widget.task;
    final isAr = widget.isAr;
    final isDark = widget.isDark;
    final muted = AppColors.textSecondary(isDark);
    final api = ref.watch(apiClientProvider);

    return AppCard(
      startAccentColor: st.isDone ? AppColors.success : AppColors.warning,
      padding: const EdgeInsets.all(15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              StatusPill(
                compact: true,
                label: st.code,
                color: AppColors.warning,
              ),
              const SizedBox(width: 6),
              StatusPill(
                compact: true,
                label: st.isDone
                    ? (isAr ? 'منجزة' : 'Done')
                    : (isAr ? 'مفتوحة' : 'Open'),
                color: st.isDone ? AppColors.success : AppColors.primaryBlue,
              ),
              const Spacer(),
              IconButton(
                icon: Icon(
                  st.isDone
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked_rounded,
                  color: st.isDone ? AppColors.success : muted,
                ),
                onPressed: () async {
                  await ref.read(projectsRepositoryProvider).updateSideTask(
                    st.id,
                    {'status': st.isDone ? 'TODO' : 'DONE'},
                  );
                  ref.invalidate(sideTasksProvider);
                },
              ),
              if (widget.currentUser?.canDeleteUpdates ?? false)
                IconButton(
                  icon: const Icon(
                    Icons.delete_outline_rounded,
                    size: 19,
                    color: AppColors.danger,
                  ),
                  onPressed: () async {
                    await ref
                        .read(projectsRepositoryProvider)
                        .deleteSideTask(st.id);
                    ref.invalidate(sideTasksProvider);
                  },
                ),
            ],
          ),
          Text(
            st.title,
            style: TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w800,
              decoration: st.isDone ? TextDecoration.lineThrough : null,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              if (st.source.isNotEmpty)
                Text(
                  '${isAr ? "المصدر" : "Source"}: ${st.source}',
                  style: TextStyle(fontSize: 12, color: muted, fontWeight: FontWeight.w600),
                ),
              if (st.createdBy != null)
                Text(
                  '${isAr ? "أنشأها" : "By"}: ${st.createdBy!.displayName}',
                  style: TextStyle(fontSize: 12, color: muted),
                ),
              if (st.completedBy != null)
                Text(
                  '✓ ${isAr ? "أنجزها" : "Done by"}: ${st.completedBy!.displayName}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.success,
                    fontWeight: FontWeight.w700,
                  ),
                ),
            ],
          ),
          if (st.description.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(st.description, style: TextStyle(fontSize: 13, color: muted)),
          ],
          if (st.whatHappened.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.success.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '${isAr ? "إيه اللي حصل:" : "What happened:"} ${st.whatHappened}',
                style: const TextStyle(fontSize: 12.5),
              ),
            ),
          ],
          const SizedBox(height: 10),
          InkWell(
            onTap: () => setState(() => _expanded = !_expanded),
            child: Row(
              children: [
                const Icon(Icons.forum_outlined, size: 16, color: AppColors.primaryBlue),
                const SizedBox(width: 6),
                Text(
                  '${isAr ? "سجل المتابعة" : "Follow-ups"} (${st.updates.length})',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primaryBlue,
                  ),
                ),
                const Spacer(),
                Icon(
                  _expanded ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                  size: 18,
                  color: muted,
                ),
              ],
            ),
          ),
          if (_expanded) ...[
            const SizedBox(height: 10),
            for (final u in st.updates)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.subtle(isDark),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          u.authorName,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const Spacer(),
                        if (widget.currentUser?.canEditUpdates ?? false)
                          IconButton(
                            icon: const Icon(Icons.edit_outlined, size: 16),
                            visualDensity: VisualDensity.compact,
                            onPressed: () async {
                              final c = TextEditingController(text: u.body);
                              final res = await showDialog<String>(
                                context: context,
                                builder: (ctx) => AlertDialog(
                                  title: Text(isAr ? 'تعديل المتابعة' : 'Edit Follow-up'),
                                  content: TextField(controller: c, maxLines: 3),
                                  actions: [
                                    TextButton(
                                      onPressed: () => Navigator.pop(ctx),
                                      child: Text(isAr ? 'إلغاء' : 'Cancel'),
                                    ),
                                    FilledButton(
                                      onPressed: () => Navigator.pop(ctx, c.text.trim()),
                                      child: Text(isAr ? 'حفظ' : 'Save'),
                                    ),
                                  ],
                                ),
                              );
                              if (res != null && res.isNotEmpty) {
                                await ref
                                    .read(projectsRepositoryProvider)
                                    .editSideTaskUpdate(u.id, res);
                                ref.invalidate(sideTasksProvider);
                              }
                            },
                          ),
                        if (widget.currentUser?.canDeleteUpdates ?? false)
                          IconButton(
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              size: 16,
                              color: AppColors.danger,
                            ),
                            visualDensity: VisualDensity.compact,
                            onPressed: () async {
                              await ref
                                  .read(projectsRepositoryProvider)
                                  .deleteSideTaskUpdate(u.id);
                              ref.invalidate(sideTasksProvider);
                            },
                          ),
                      ],
                    ),
                    Text(u.body, style: const TextStyle(fontSize: 13)),
                    if (u.photos.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: u.photos
                            .map(
                              (ph) => ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: CachedNetworkImage(
                                  imageUrl: api.resolveMediaUrl(ph.thumbnailUrl),
                                  width: 64,
                                  height: 64,
                                  fit: BoxFit.cover,
                                ),
                              ),
                            )
                            .toList(),
                      ),
                    ],
                  ],
                ),
              ),
            Row(
              children: [
                IconButton(
                  icon: Badge(
                    isLabelVisible: _pickedPaths.isNotEmpty,
                    label: Text('${_pickedPaths.length}'),
                    child: const Icon(Icons.photo_library_outlined, size: 20),
                  ),
                  onPressed: () async {
                    final imgs = await _picker.pickMultiImage();
                    if (imgs.isNotEmpty) {
                      setState(() {
                        _pickedPaths.addAll(imgs.map((e) => e.path));
                      });
                    }
                  },
                ),
                Expanded(
                  child: TextField(
                    controller: _followupCtrl,
                    decoration: InputDecoration(
                      hintText: isAr ? 'اكتب متابعة...' : 'Write follow-up...',
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                IconButton.filled(
                  onPressed: _sending ? null : _sendFollowup,
                  icon: _sending
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.send_rounded, size: 18),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
