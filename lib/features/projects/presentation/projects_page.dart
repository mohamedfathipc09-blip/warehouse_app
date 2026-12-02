import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/format.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/states.dart';
import '../../audit/data/audit_repository.dart';
import '../../auth/presentation/auth_providers.dart';
import '../domain/models.dart';
import 'projects_providers.dart';

/// Admin: manage the projects list (add / edit / close / reopen).
class ProjectsPage extends ConsumerWidget {
  const ProjectsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final projects = ref.watch(projectsProvider);
    return PageBody(
      maxWidth: 800,
      child: asyncBody(
        projects,
        (list) => Stack(children: [
          ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 90), children: [
            if (list.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 60),
                child: Center(child: Text('مفيش مشاريع لسه. ضيف أول مشروع.')),
              ),
            for (final p in list) _ProjectTile(p),
          ]),
          Positioned(
            left: 16, bottom: 16,
            child: FloatingActionButton.extended(
              heroTag: 'newProject',
              onPressed: () => showDialog(
                  context: context, builder: (_) => const ProjectFormDialog()),
              icon: const Icon(Icons.add),
              label: const Text('مشروع جديد'),
            ),
          ),
        ]),
        loading: const SkeletonList(),
      ),
    );
  }
}

class _ProjectTile extends ConsumerWidget {
  const _ProjectTile(this.p);
  final Project p;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        onTap: () => context.go('/projects/${p.id}'),
        leading: CircleAvatar(
          backgroundColor: p.isActive ? cs.primaryContainer : cs.surfaceContainerHighest,
          child: Icon(Icons.apartment,
              color: p.isActive ? cs.onPrimaryContainer : cs.outline),
        ),
        title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text([
          if (p.client.isNotEmpty) 'العميل: ${p.client}',
          if (p.location.isNotEmpty) p.location,
          if (p.createdAt != null) 'بدأ ${fmtDate(p.createdAt!)}',
        ].join('  •  ')),
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          Chip(
            label: Text(p.isActive ? 'شغال' : 'خلص'),
            backgroundColor: p.isActive
                ? cs.primaryContainer
                : cs.surfaceContainerHighest,
            side: BorderSide.none,
            visualDensity: VisualDensity.compact,
          ),
          PopupMenuButton<String>(
            onSelected: (v) async {
              final repo = ref.read(projectsRepositoryProvider);
              try {
                if (v == 'edit') {
                  showDialog(
                      context: context,
                      builder: (_) => ProjectFormDialog(project: p));
                } else if (v == 'toggle') {
                  await repo.setStatus(p.id, p.isActive ? 'done' : 'active');
                  unawaited(ref.read(auditRepositoryProvider).log(
                      ref.read(currentUserProvider).value!,
                      action: p.isActive ? 'إقفال مشروع' : 'إعادة فتح مشروع',
                      targetType: 'project',
                      targetName: p.name));
                  if (context.mounted) {
                    showMsg(context, p.isActive ? 'اتقفل المشروع.' : 'اتفتح المشروع تاني.');
                  }
                }
              } catch (e) {
                if (context.mounted) showMsg(context, '$e', error: true);
              }
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'edit', child: Text('تعديل البيانات')),
              PopupMenuItem(
                  value: 'toggle',
                  child: Text(p.isActive ? 'قفل المشروع (خلص)' : 'فتح المشروع تاني')),
            ],
          ),
        ]),
      ),
    );
  }
}

/// Add / edit project dialog.
class ProjectFormDialog extends ConsumerStatefulWidget {
  const ProjectFormDialog({super.key, this.project});
  final Project? project;
  @override
  ConsumerState<ProjectFormDialog> createState() => _ProjectFormDialogState();
}

class _ProjectFormDialogState extends ConsumerState<ProjectFormDialog> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.project?.name ?? '');
  late final _client = TextEditingController(text: widget.project?.client ?? '');
  late final _location =
      TextEditingController(text: widget.project?.location ?? '');
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _client.dispose();
    _location.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await ref.read(projectsRepositoryProvider).saveProject(
            id: widget.project?.id,
            name: _name.text,
            client: _client.text,
            location: _location.text,
            status: widget.project?.status ?? 'active',
          );
      if (widget.project != null) {
        unawaited(ref.read(auditRepositoryProvider).log(
            ref.read(currentUserProvider).value!,
            action: 'تعديل مشروع',
            targetType: 'project',
            targetName: _name.text.trim()));
      }
      if (mounted) {
        Navigator.pop(context);
        showMsg(context, widget.project == null ? 'اتضاف المشروع.' : 'اتعدل المشروع.');
      }
    } catch (e) {
      if (mounted) showMsg(context, '$e', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.project == null ? 'مشروع جديد' : 'تعديل المشروع'),
      content: Form(
        key: _form,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextFormField(
            controller: _name,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'اسم المشروع'),
            validator: (v) =>
                (v ?? '').trim().isEmpty ? 'اكتب اسم المشروع' : null,
          ),
          const SizedBox(height: 10),
          TextFormField(
              controller: _client,
              decoration: const InputDecoration(labelText: 'العميل (اختياري)')),
          const SizedBox(height: 10),
          TextFormField(
              controller: _location,
              decoration: const InputDecoration(labelText: 'الموقع (اختياري)')),
        ]),
      ),
      actions: [
        TextButton(
            onPressed: _busy ? null : () => Navigator.pop(context),
            child: const Text('إلغاء')),
        FilledButton(
          onPressed: _busy ? null : _save,
          child: _busy
              ? const SizedBox(
                  height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('حفظ'),
        ),
      ],
    );
  }
}
