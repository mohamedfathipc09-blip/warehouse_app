import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/common.dart';
import '../../../core/widgets/states.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../inventory/domain/models.dart';
import '../../inventory/presentation/inventory_providers.dart';
import '../data/purchase_repository.dart';
import '../domain/purchase.dart';

final _purchasesProvider = StreamProvider<List<PurchaseRequest>>(
    (ref) => ref.watch(purchaseRepositoryProvider).watchAll());

/// Admin: purchase requests, plus a shortcut list of low-stock items.
class PurchasesPage extends ConsumerWidget {
  const PurchasesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reqs = ref.watch(_purchasesProvider);
    final itemsAsync = ref.watch(itemsProvider);
    return Scaffold(
      body: reqs.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(error: '$e'),
        data: (list) {
          final low = (itemsAsync.value ?? [])
              .where((i) => i.qty <= i.minQty)
              .toList();
          final requested =
              list.where((r) => r.status == PurchaseStatus.requested).toList();
          final ordered =
              list.where((r) => r.status == PurchaseStatus.ordered).toList();
          final received =
              list.where((r) => r.status == PurchaseStatus.received).toList();
          final title = Theme.of(context).textTheme.titleMedium;
          return ListView(padding: const EdgeInsets.all(16), children: [
            Text('أصناف وصلت للحد الأدنى (${low.length})', style: title),
            const SizedBox(height: 8),
            if (low.isEmpty)
              const Card(
                  child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(
                          child: Text('مفيش أصناف تحت الحد الأدنى.')))),
            for (final i in low)
              _LowTile(item: i, onRequest: () => _requestDialog(context, ref, i)),
            const SizedBox(height: 24),
            Text('مطلوب (${requested.length})', style: title),
            const SizedBox(height: 8),
            if (requested.isEmpty)
              const Card(
                  child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: Text('مفيش طلبات جديدة.')))),
            for (final r in requested)
              _ReqTile(
                  r: r,
                  action: TextButton(
                      onPressed: () => _markOrdered(context, ref, r),
                      child: const Text('اتطلب من المورد'))),
            const SizedBox(height: 24),
            Text('مطلوب من المورد (${ordered.length})', style: title),
            const SizedBox(height: 8),
            if (ordered.isEmpty)
              const Card(
                  child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: Text('مفيش طلبات عند المورد.')))),
            for (final r in ordered)
              _ReqTile(
                  r: r,
                  action: FilledButton.tonal(
                      onPressed: () => _receiveDialog(context, ref, r),
                      child: const Text('تم الاستلام'))),
            const SizedBox(height: 24),
            Text('تم الاستلام (${received.length})', style: title),
            const SizedBox(height: 8),
            for (final r in received.take(30)) _ReqTile(r: r),
          ]);
        },
      ),
    );
  }

  Future<void> _markOrdered(
      BuildContext context, WidgetRef ref, PurchaseRequest r) async {
    try {
      await ref.read(purchaseRepositoryProvider).markOrdered(r.id);
      if (context.mounted) showMsg(context, 'اتعلم إنه اتطلب من المورد.');
    } catch (e) {
      if (context.mounted) showMsg(context, '$e', error: true);
    }
  }

  Future<void> _requestDialog(
      BuildContext context, WidgetRef ref, Item item) async {
    final admin = ref.read(currentUserProvider).value!;
    final suggest = item.minQty * 2 - item.qty;
    final supplier = TextEditingController();
    final qty = TextEditingController(text: '${suggest > 0 ? suggest : item.minQty}');
    final price = TextEditingController();
    final note = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('طلب شراء: ${item.name}'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('المتاح دلوقتي: ${item.qty} ${item.unit} - الحد الأدنى: ${item.minQty}'),
          const SizedBox(height: 12),
          TextField(
              controller: supplier,
              decoration: const InputDecoration(labelText: 'المورد')),
          const SizedBox(height: 12),
          TextField(
              controller: qty,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: 'الكمية (${item.unit})')),
          const SizedBox(height: 12),
          TextField(
              controller: price,
              keyboardType: TextInputType.number,
              decoration:
                  const InputDecoration(labelText: 'سعر الوحدة (اختياري)')),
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
              child: const Text('سجل الطلب')),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    try {
      await ref.read(purchaseRepositoryProvider).create(
          user: admin,
          item: item,
          supplier: supplier.text,
          qty: int.tryParse(qty.text.trim()) ?? 0,
          unitPrice: double.tryParse(price.text.trim()),
          note: note.text);
      if (context.mounted) showMsg(context, 'اتسجل طلب الشراء.');
    } catch (e) {
      if (context.mounted) showMsg(context, '$e', error: true);
    }
  }

  Future<void> _receiveDialog(
      BuildContext context, WidgetRef ref, PurchaseRequest r) async {
    final admin = ref.read(currentUserProvider).value!;
    final qty = TextEditingController(text: '${r.qty}');
    final price =
        TextEditingController(text: r.unitPrice == null ? '' : '${r.unitPrice}');
    final note = TextEditingController(text: r.note);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('استلام: ${r.itemName}'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('المورد: ${r.supplier}'),
          const SizedBox(height: 12),
          TextField(
              controller: qty,
              keyboardType: TextInputType.number,
              decoration:
                  InputDecoration(labelText: 'الكمية المستلمة (${r.unit})')),
          const SizedBox(height: 12),
          TextField(
              controller: price,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                  labelText: 'سعر الوحدة النهائي (اختياري)')),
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
              child: const Text('استلام وإضافة للمخزون')),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    try {
      await ref.read(purchaseRepositoryProvider).receive(
          user: admin,
          req: r,
          qty: int.tryParse(qty.text.trim()) ?? 0,
          unitPrice: double.tryParse(price.text.trim()),
          note: note.text);
      if (context.mounted) showMsg(context, 'اتسلمت واتضافت للمخزون.');
    } catch (e) {
      if (context.mounted) showMsg(context, '$e', error: true);
    }
  }
}

class _LowTile extends StatelessWidget {
  const _LowTile({required this.item, required this.onRequest});
  final Item item;
  final VoidCallback onRequest;

  @override
  Widget build(BuildContext context) {
    final empty = item.qty <= 0;
    return Card(
      child: ListTile(
        leading: Icon(Icons.warning_amber_rounded,
            color: empty ? Colors.red : Colors.orange),
        title: Text(item.name),
        subtitle: Text(empty
            ? 'خلص خالص - الحد الأدنى ${item.minQty} ${item.unit}'
            : 'المتاح ${item.qty} ${item.unit} - الحد الأدنى ${item.minQty}'),
        trailing: TextButton(onPressed: onRequest, child: const Text('اطلب شراء')),
      ),
    );
  }
}

class _ReqTile extends StatelessWidget {
  const _ReqTile({required this.r, this.action});
  final PurchaseRequest r;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final color = switch (r.status) {
      PurchaseStatus.requested => Colors.orange,
      PurchaseStatus.ordered => Colors.blue,
      PurchaseStatus.received => Colors.green,
    };
    final price = r.unitPrice == null
        ? ''
        : ' - ${r.unitPrice} ج/${r.unit} (إجمالي ${r.total})';
    final note = r.note.isEmpty ? '' : ' - ${r.note}';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('${r.itemName} × ${r.qty} ${r.unit}',
              style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 4),
          Text(r.status.label, style: TextStyle(color: color)),
          const SizedBox(height: 4),
          Text('المورد: ${r.supplier}$price$note - ${r.byName}'),
          if (action != null) ...[
            const SizedBox(height: 8),
            Align(alignment: AlignmentDirectional.centerStart, child: action!),
          ],
        ]),
      ),
    );
  }
}
