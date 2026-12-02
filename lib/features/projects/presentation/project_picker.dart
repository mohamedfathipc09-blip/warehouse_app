import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/common.dart';
import '../domain/models.dart';
import 'projects_providers.dart';

/// A form field that picks an active project from a searchable sheet,
/// with quick-add when the name is not in the list.
class ProjectField extends ConsumerStatefulWidget {
  const ProjectField({super.key, required this.onChanged});
  final ValueChanged<Project?> onChanged;
  @override
  ConsumerState<ProjectField> createState() => ProjectFieldState();
}

class ProjectFieldState extends ConsumerState<ProjectField> {
  Project? _selected;
  String? _error;

  void clear() => setState(() {
        _selected = null;
        _error = null;
      });

  Future<void> _open() async {
    final picked = await showModalBottomSheet<Project>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _ProjectSheet(),
    );
    if (picked != null) {
      setState(() {
        _selected = picked;
        _error = null;
      });
      widget.onChanged(picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return InkWell(
      onTap: _open,
      borderRadius: BorderRadius.circular(12),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: 'المشروع',
          errorText: _error,
          suffixIcon: const Icon(Icons.search),
        ),
        child: Text(
          _selected?.name ?? 'اختار المشروع',
          style: TextStyle(
              color: _selected == null ? cs.onSurfaceVariant : cs.onSurface),
        ),
      ),
    );
  }
}

class _ProjectSheet extends ConsumerStatefulWidget {
  const _ProjectSheet();
  @override
  ConsumerState<_ProjectSheet> createState() => _ProjectSheetState();
}

class _ProjectSheetState extends ConsumerState<_ProjectSheet> {
  final _search = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _quickAdd() async {
    final name = _search.text.trim();
    if (name.isEmpty || _busy) return;
    setState(() => _busy = true);
    try {
      final id =
          await ref.read(projectsRepositoryProvider).saveProject(name: name);
      if (!mounted) return;
      Navigator.pop(context,
          Project(id: id, name: name, client: '', location: '', status: 'active'));
    } catch (e) {
      if (mounted) showMsg(context, '$e', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final projects = ref.watch(activeProjectsProvider);
    final q = _search.text.trim();
    return Padding(
      padding: EdgeInsets.only(
          left: 16, right: 16, top: 16,
          bottom: MediaQuery.viewInsetsOf(context).bottom + 16),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(
          controller: _search,
          autofocus: true,
          decoration: const InputDecoration(
              labelText: 'ابحث عن المشروع', prefixIcon: Icon(Icons.search)),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 8),
        Flexible(
          child: asyncBody(
            projects,
            (list) {
              final filtered = q.isEmpty
                  ? list
                  : list.where((p) => p.name.contains(q)).toList();
              final exact = filtered.any((p) => p.name.trim() == q);
              return ListView(shrinkWrap: true, children: [
                for (final p in filtered)
                  ListTile(
                    leading: const Icon(Icons.apartment),
                    title: Text(p.name),
                    subtitle:
                        p.location.isEmpty ? null : Text(p.location),
                    onTap: () => Navigator.pop(context, p),
                  ),
                if (q.isNotEmpty && !exact)
                  ListTile(
                    leading: const Icon(Icons.add_circle_outline),
                    title: Text('إضافة "$q" كمشروع جديد'),
                    enabled: !_busy,
                    onTap: _quickAdd,
                  ),
                if (filtered.isEmpty && q.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: Text('مفيش مشاريع شغالة. ابحث وضيف جديد.')),
                  ),
              ]);
            },
            loading: const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator())),
          ),
        ),
      ]),
    );
  }
}
