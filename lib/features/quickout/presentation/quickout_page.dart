import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/widgets/common.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../inventory/presentation/inventory_providers.dart';
import '../../projects/domain/models.dart';
import '../../projects/presentation/project_picker.dart';
import '../../withdrawals/data/withdrawal_repository.dart';
import '../data/cart.dart';
import 'receipt_pdf.dart';

/// Quick withdrawal: pick several items (or scan), one project,
/// one transaction, optional PDF receipt.
class QuickOutPage extends ConsumerStatefulWidget {
  const QuickOutPage({super.key});
  @override
  ConsumerState<QuickOutPage> createState() => _QuickOutPageState();
}

class _QuickOutPageState extends ConsumerState<QuickOutPage> {
  final _projectKey = GlobalKey<ProjectFieldState>();
  final _note = TextEditingController();
  Project? _picked;
  ReceiptData? _lastReceipt;
  bool _busy = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _addFromScan() async {
    final id = await context.push<String>('/scan');
    if (id == null || !mounted) return;
    final items = ref.read(itemsProvider).value ?? [];
    final it = findItem(items, id);
    if (it == null) {
      showMsg(context, 'الكود ده مش لصنف موجود عندك.', error: true);
      return;
    }
    ref.read(cartProvider.notifier).add(it);
    showMsg(context, 'اتضاف: ${it.name}');
  }

  Future<void> _downloadLastReceipt() async {
    final data = _lastReceipt;
    if (data == null) return;
    try {
      await saveReceiptPdf(data);
    } catch (e) {
      if (mounted) showMsg(context, 'فشل تحميل الإيصال: $e', error: true);
    }
  }

  Future<void> _confirm() async {
    final cart = ref.read(cartProvider);
    final user = ref.read(currentUserProvider).value!;
    if (cart.isEmpty) {
      showMsg(context, 'السلة فاضية. ضيف أصناف الأول.', error: true);
      return;
    }
    if (_picked == null) {
      showMsg(context, 'اختار المشروع الأول.', error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      // Technician lines over the item's per-withdrawal limit go to the admin
      // as approval requests instead of executing.
      final over = user.isAdmin
          ? <CartLine>[]
          : cart
              .where((l) => l.item.maxWithdraw > 0 && l.qty > l.item.maxWithdraw)
              .toList();
      final within = cart.where((l) => !over.contains(l)).toList();
      if (over.isNotEmpty) {
        await ref.read(withdrawalRepositoryProvider).requestAll(
            user: user,
            lines: over,
            project: _picked!.name,
            projectId: _picked!.id,
            note: _note.text);
        for (final l in over) {
          ref.read(cartProvider.notifier).remove(l.item.id);
        }
        if (mounted) {
          showMsg(context,
              'كمية أكبر من الحد المسموح لـ ${over.map((l) => l.item.name).join('، ')} - الطلب اتبعت للمدير للموافقة.');
        }
        if (within.isEmpty) {
          _note.clear();
          setState(() => _busy = false);
          return;
        }
      }
      final receiptId =
          await ref.read(inventoryRepositoryProvider).applyCartWithdrawal(
                user: user,
                lines: within,
                project: _picked!.name,
                projectId: _picked!.id,
                note: _note.text,
              );
      final data = ReceiptData(
        receiptId: receiptId.substring(0, 8).toUpperCase(),
        project: _picked!.name,
        byName: user.name,
        ts: DateTime.now(),
        lines: [
          for (final l in within) ReceiptLine(l.item.name, l.item.unit, l.qty)
        ],
        note: _note.text.trim(),
      );
      ref.read(cartProvider.notifier).clear();
      _projectKey.currentState?.clear();
      _note.clear();
      if (!mounted) return;
      setState(() {
        _picked = null;
        _lastReceipt = data;
      });
      showMsg(context, 'تم السحب دفعة واحدة بنجاح.');
    } catch (e) {
      if (mounted) showMsg(context, '$e', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cart = ref.watch(cartProvider);
    final totalQty = cart.fold<int>(0, (s, l) => s + l.qty);
    return PageBody(
      maxWidth: 700,
      child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          children: [
            Wrap(spacing: 8, runSpacing: 8, children: [
              FilledButton.tonalIcon(
                style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
                onPressed: _busy
                    ? null
                    : () => showModalBottomSheet(
                          context: context,
                          isScrollControlled: true,
                          useSafeArea: true,
                          showDragHandle: true,
                          builder: (_) => const _ItemPickSheet(),
                        ),
                icon: const Icon(Icons.playlist_add),
                label: const Text('إضافة صنف'),
              ),
              FilledButton.tonalIcon(
                style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
                onPressed: _busy ? null : _addFromScan,
                icon: const Icon(Icons.qr_code_scanner),
                label: const Text('مسح QR'),
              ),
            ]),
            const SizedBox(height: 12),
            SectionCard(
              title: 'سلة السحب (${cart.length})',
              child: cart.isEmpty
                  ? const Text('السلة فاضية. ضيف أصناف بالبحث أو بمسح QR.')
                  : Column(children: [
                      for (final l in cart)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: ItemThumb(l.item.thumb, size: 40, radius: 8),
                          title: Text(l.item.name),
                          subtitle:
                              Text('المتاح: ${l.item.qty} ${l.item.unit}'),
                          trailing:
                              Row(mainAxisSize: MainAxisSize.min, children: [
                            IconButton(
                                tooltip: 'نقص',
                                onPressed: () => ref
                                    .read(cartProvider.notifier)
                                    .setQty(l.item.id, l.qty - 1),
                                icon:
                                    const Icon(Icons.remove_circle_outline)),
                            Text('${l.qty}',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700, fontSize: 16)),
                            IconButton(
                                tooltip: 'زود',
                                onPressed: () => ref
                                    .read(cartProvider.notifier)
                                    .setQty(l.item.id, l.qty + 1),
                                icon: const Icon(Icons.add_circle_outline)),
                            IconButton(
                                tooltip: 'شيل من السلة',
                                onPressed: () => ref
                                    .read(cartProvider.notifier)
                                    .remove(l.item.id),
                                icon: const Icon(Icons.delete_outline)),
                          ]),
                        ),
                    ]),
            ),
            SectionCard(
              title: 'بيانات السحب',
              child: Column(children: [
                ProjectField(key: _projectKey, onChanged: (p) => _picked = p),
                const SizedBox(height: 12),
                TextField(
                    controller: _note,
                    decoration: const InputDecoration(
                        labelText: 'ملاحظة على الإيصال (اختياري)')),
              ]),
            ),
            FilledButton.icon(
              onPressed: _busy ? null : _confirm,
              icon: _busy
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.check_circle_outline),
              label: Text('تأكيد سحب ${cart.length} صنف ($totalQty قطعة)'),
            ),
            if (_lastReceipt != null) ...[
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: _downloadLastReceipt,
                icon: const Icon(Icons.picture_as_pdf_outlined),
                label: Text(
                    'تحميل إيصال آخر سحب (${_lastReceipt!.receiptId}) PDF'),
              ),
            ],
          ]),
    );
  }
}

class _ItemPickSheet extends ConsumerStatefulWidget {
  const _ItemPickSheet();
  @override
  ConsumerState<_ItemPickSheet> createState() => _ItemPickSheetState();
}

class _ItemPickSheetState extends ConsumerState<_ItemPickSheet> {
  final _search = TextEditingController();
  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final items = ref.watch(itemsProvider);
    final q = _search.text.trim().toLowerCase();
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.82,
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 4,
          bottom: MediaQuery.viewInsetsOf(context).bottom + 16,
        ),
        child: Column(children: [
          TextField(
            controller: _search,
            autofocus: true,
            decoration: const InputDecoration(
                labelText: 'ابحث عن صنف', prefixIcon: Icon(Icons.search)),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: asyncBody(
              items,
              (list) {
                final inCart =
                    ref.watch(cartProvider).map((l) => l.item.id).toSet();
                final filtered = list
                    .where((i) =>
                        i.qty > 0 &&
                        (q.isEmpty || i.name.toLowerCase().contains(q)))
                    .toList();
                if (filtered.isEmpty) {
                  return const Center(
                      child: Text('مفيش أصناف متاحة بالاسم ده.'));
                }
                return ListView(children: [
                  for (final it in filtered)
                    ListTile(
                      leading: ItemThumb(it.thumb, size: 40, radius: 8),
                      title: Text(it.name),
                      subtitle: Text('المتاح: ${it.qty} ${it.unit}'),
                      trailing: inCart.contains(it.id)
                          ? const Icon(Icons.check_circle, size: 20)
                          : null,
                      onTap: () {
                        ref.read(cartProvider.notifier).add(it);
                        Navigator.pop(context);
                      },
                    ),
                ]);
              },
              loading: const Center(child: CircularProgressIndicator()),
            ),
          ),
        ]),
      ),
    );
  }
}