import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/common.dart';
import '../../../core/widgets/states.dart';
import '../../auth/domain/app_user.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../inventory/presentation/inventory_providers.dart';
import '../data/custody_repository.dart';
import '../domain/custody.dart';

final _allCustodyProvider = StreamProvider<List<Custody>>(
    (ref) => ref.watch(custodyRepositoryProvider).watchAll());
final _techsProvider = StreamProvider<List<AppUser>>(
    (ref) => ref.watch(custodyRepositoryProvider).watchTechnicians());

/// Admin: all custody (عهدة) - open first, with handover + return actions.
class CustodyPage extends ConsumerWidget {
  const CustodyPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(_allCustodyProvider);
    // Warm the pickers' data so the handover dialog opens instantly.
    ref.watch(itemsProvider);
    ref.watch(_techsProvider);
    return Scaffold(
      body: list.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(error: '$e'),
        data: (items) {
          final open = items.where((c) => c.isOpen).toList();
          final returned = items.where((c) => !c.isOpen).toList();
          return ListView(padding: const EdgeInsets.all(16), children: [
            Text('العهدة المفتوحة (${open.length})',
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: () => _giveDialog(context, ref),
              icon: const Icon(Icons.add),
              label: const Text('تسليم عهدة'),
            ),
            const SizedBox(height: 8),
            if (open.isEmpty)
              const Card(
                  child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: Text('مفيش عهدة مفتوحة دلوقتي.')))),
            for (final c in open) _CustodyTile(c: c, onReturn: () => _returnDialog(context, ref, c)),
            const SizedBox(height: 24),
            Text('عهدة مرجعة (${returned.length})',
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            for (final c in returned.take(30)) _CustodyTile(c: c),
          ]);
        },
      ),
    );
  }

  Future<void> _returnDialog(BuildContext context, WidgetRef ref, Custody c) async {
    final condition = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text('إرجاع: ${c.itemName}'),
        children: [
          SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, 'سليم'),
              child: const Text('سليم - يرجع المخزون')),
          SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, 'تالف'),
              child: const Text('تالف - مش هيرجع المخزون')),
        ],
      ),
    );
    if (condition == null || !context.mounted) return;
    try {
      final admin = ref.read(currentUserProvider).value!;
      await ref
          .read(custodyRepositoryProvider)
          .returnCustody(admin: admin, custodyId: c.id, condition: condition);
      if (context.mounted) showMsg(context, 'اتقفلت العهدة ($condition).');
    } catch (e) {
      if (context.mounted) showMsg(context, '$e', error: true);
    }
  }

  Future<void> _giveDialog(BuildContext context, WidgetRef ref) async {
    final admin = ref.read(currentUserProvider).value!;
    final tools = (ref.read(itemsProvider).value ?? [])
        .where((i) => i.kind == 'tool' && i.qty > 0)
        .toList();
    final techs = ref.read(_techsProvider).value ?? [];
    if (tools.isEmpty) {
      showMsg(context, 'مفيش أصناف نوعها عدة فيها رصيد. ضيف عدة من المخزون الأول.',
          error: true);
      return;
    }
    if (techs.isEmpty) {
      showMsg(context, 'مفيش فنيين نشطين.', error: true);
      return;
    }
    String itemId = tools.first.id;
    String techId = techs.first.uid;
    final qty = TextEditingController(text: '1');
    final note = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) => AlertDialog(
          title: const Text('تسليم عهدة'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            DropdownButtonFormField<String>(
              initialValue: itemId,
              decoration: const InputDecoration(labelText: 'العدة'),
              items: [
                for (final t in tools)
                  DropdownMenuItem(
                      value: t.id, child: Text('${t.name} (متاح ${t.qty})')),
              ],
              onChanged: (v) => setSt(() => itemId = v ?? itemId),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: techId,
              decoration: const InputDecoration(labelText: 'المستخدم'),
              items: [
                for (final t in techs)
                  DropdownMenuItem(value: t.uid, child: Text(t.name)),
              ],
              onChanged: (v) => setSt(() => techId = v ?? techId),
            ),
            const SizedBox(height: 12),
            TextField(
                controller: qty,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'الكمية')),
            const SizedBox(height: 12),
            TextField(
                controller: note,
                decoration: const InputDecoration(labelText: 'ملاحظة (اختياري)')),
          ]),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('إلغاء')),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('تسليم')),
          ],
        ),
      ),
    );
    if (ok != true || !context.mounted) return;
    final q = int.tryParse(qty.text.trim()) ?? 0;
    final tech = techs.firstWhere((t) => t.uid == techId);
    try {
      await ref.read(custodyRepositoryProvider).giveCustody(
          admin: admin,
          itemId: itemId,
          techUid: tech.uid,
          techName: tech.name,
          qty: q,
          note: note.text);
      if (context.mounted) showMsg(context, 'اتسلمت العهدة لـ ${tech.name}.');
    } catch (e) {
      if (context.mounted) showMsg(context, '$e', error: true);
    }
  }
}

class _CustodyTile extends StatelessWidget {
  const _CustodyTile({required this.c, this.onReturn});
  final Custody c;
  final VoidCallback? onReturn;

  @override
  Widget build(BuildContext context) {
    final date = c.givenAt;
    final dateTxt = date == null
        ? ''
        : '${date.year}/${date.month.toString().padLeft(2, '0')}/${date.day.toString().padLeft(2, '0')}';
    return Card(
      child: ListTile(
        leading: Icon(c.isOpen ? Icons.handyman : Icons.assignment_turned_in,
            color: c.isOpen ? Colors.orange : Colors.green),
        title: Text('${c.itemName} × ${c.qty}'),
        subtitle: Text(
            '${c.userName} - $dateTxt${c.note.isEmpty ? '' : ' - ${c.note}'}'
            '${c.isOpen ? '' : ' - رجعت (${c.condition})'}'),
        trailing: c.isOpen && onReturn != null
            ? TextButton(onPressed: onReturn, child: const Text('إرجاع'))
            : null,
      ),
    );
  }
}
