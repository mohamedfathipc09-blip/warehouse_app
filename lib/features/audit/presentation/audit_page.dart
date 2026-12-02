import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/states.dart';
import '../data/audit_repository.dart';

final _auditProvider = StreamProvider<List<AuditEntry>>(
    (ref) => ref.watch(auditRepositoryProvider).watchAll());

/// Admin: who edited / deleted / changed permissions, newest first.
class AuditPage extends ConsumerWidget {
  const AuditPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entries = ref.watch(_auditProvider);
    return Scaffold(
      body: entries.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(error: '$e'),
        data: (list) => ListView(padding: const EdgeInsets.all(16), children: [
          Text('سجل التدقيق (${list.length})',
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 4),
          const Text('كل تعديل أو حذف أو تغيير صلاحيات بيتسجل هنا بالوقت واسم اللي عمله.'),
          const SizedBox(height: 8),
          if (list.isEmpty)
            const Card(
                child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: Text('لسه مفيش حركات مسجلة.')))),
          for (final e in list) _AuditTile(e: e),
        ]),
      ),
    );
  }
}

class _AuditTile extends StatelessWidget {
  const _AuditTile({required this.e});
  final AuditEntry e;

  @override
  Widget build(BuildContext context) {
    final icon = switch (e.targetType) {
      'item' => Icons.inventory_2_outlined,
      'user' => Icons.person_outline,
      'project' => Icons.apartment,
      _ => Icons.history,
    };
    final t = e.ts;
    final when = t == null
        ? ''
        : '${t.year}/${t.month.toString().padLeft(2, '0')}/${t.day.toString().padLeft(2, '0')} ${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
    return Card(
      child: ListTile(
        leading: Icon(icon),
        title: Text('${e.action}: ${e.targetName}'),
        subtitle: Text(
            '$when - ${e.byName}${e.details.isEmpty ? '' : ' - ${e.details}'}'),
      ),
    );
  }
}
