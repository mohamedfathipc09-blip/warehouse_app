import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/common.dart';
import '../../../core/widgets/states.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../inventory/domain/models.dart';
import '../../inventory/presentation/inventory_providers.dart';

/// Admin: stock-taking (جرد) - count the real qty and settle the difference.
class StocktakePage extends ConsumerWidget {
  const StocktakePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(itemsProvider);
    return Scaffold(
      body: items.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(error: '$e'),
        data: (list) => ListView(padding: const EdgeInsets.all(16), children: [
          Text('الجرد (${list.length} صنف)',
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 4),
          const Text(
              'عد الكمية الفعلية في المخزن وسجلها هنا. لو مختلفة عن النظام هيتسجل فرق تسوية بالسبب.'),
          const SizedBox(height: 8),
          for (final i in list) _CountCard(item: i),
        ]),
      ),
    );
  }
}

class _CountCard extends ConsumerStatefulWidget {
  const _CountCard({required this.item});
  final Item item;

  @override
  ConsumerState<_CountCard> createState() => _CountCardState();
}

class _CountCardState extends ConsumerState<_CountCard> {
  final _actual = TextEditingController();
  final _reason = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _actual.dispose();
    _reason.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final actual = int.tryParse(_actual.text.trim());
    if (actual == null) {
      showMsg(context, 'اكتب الكمية الفعلية كرقم صحيح.', error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      final admin = ref.read(currentUserProvider).value!;
      await ref.read(inventoryRepositoryProvider).adjustStock(
          user: admin,
          itemId: widget.item.id,
          actualQty: actual,
          reason: _reason.text);
      if (mounted) {
        _actual.clear();
        _reason.clear();
        showMsg(context, 'اتسجلت التسوية.');
      }
    } catch (e) {
      if (mounted) showMsg(context, '$e', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(item.name, style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 4),
          Text(
              'المتاح في النظام: ${item.qty} ${item.unit} - الحد الأدنى: ${item.minQty}'),
          const SizedBox(height: 8),
          TextField(
              controller: _actual,
              keyboardType: TextInputType.number,
              decoration:
                  InputDecoration(labelText: 'الكمية الفعلية (${item.unit})')),
          const SizedBox(height: 8),
          TextField(
              controller: _reason,
              decoration: const InputDecoration(
                  labelText: 'سبب التسوية (فرق جرد، تالف، هالك...)')),
          const SizedBox(height: 8),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: FilledButton.tonal(
              onPressed: _busy ? null : _submit,
              child: const Text('سجل التسوية'),
            ),
          ),
        ]),
      ),
    );
  }
}
