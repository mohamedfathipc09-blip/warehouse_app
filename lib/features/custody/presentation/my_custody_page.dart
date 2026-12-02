import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/states.dart';
import '../../auth/presentation/auth_providers.dart';
import '../data/custody_repository.dart';
import '../domain/custody.dart';

final _mineProvider = StreamProvider<List<Custody>>((ref) {
  final uid = ref.watch(currentUserProvider).value?.uid ?? '';
  return ref.watch(custodyRepositoryProvider).watchMine(uid);
});

/// Technician: "عهدتي" - the tools currently in their hands (read-only;
/// returns are done by the admin when the tool comes back).
class MyCustodyPage extends ConsumerWidget {
  const MyCustodyPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(_mineProvider);
    return Scaffold(
      body: list.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(error: '$e'),
        data: (items) {
          final open = items.where((c) => c.isOpen).toList();
          final returned = items.where((c) => !c.isOpen).toList();
          return ListView(padding: const EdgeInsets.all(16), children: [
            Text('عهدتي الحالية (${open.length})',
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            if (open.isEmpty)
              const Card(
                  child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: Text('مفيش عهدة عليك دلوقتي.')))),
            for (final c in open)
              Card(
                child: ListTile(
                  leading: const Icon(Icons.handyman, color: Colors.orange),
                  title: Text('${c.itemName} × ${c.qty}'),
                  subtitle: Text(c.note.isEmpty
                      ? 'عندك من ${c.givenAt?.toString().substring(0, 10) ?? ''}'
                      : c.note),
                ),
              ),
            const SizedBox(height: 24),
            Text('رجعت قبل كده (${returned.length})',
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            for (final c in returned.take(30))
              Card(
                child: ListTile(
                  leading: const Icon(Icons.assignment_turned_in,
                      color: Colors.green),
                  title: Text('${c.itemName} × ${c.qty}'),
                  subtitle: Text('رجعت (${c.condition})'),
                ),
              ),
          ]);
        },
      ),
    );
  }
}
