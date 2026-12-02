import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/format.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/states.dart';
import '../../auth/presentation/auth_providers.dart';
import '../data/purchase_request_repository.dart';
import '../domain/purchase_request.dart';
import 'request_pdf.dart';
import 'request_widgets.dart';

final _mineProvider = StreamProvider<List<PurchaseRequest>>((ref) {
  final uid = ref.watch(currentUserProvider).value?.uid ?? '';
  return ref.watch(purchaseRequestRepositoryProvider).watchMine(uid);
});

/// Technician: "طلباتي" - his purchase requests with their live status.
class MyRequestsPage extends ConsumerWidget {
  const MyRequestsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(_mineProvider);
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/myrequests/new'),
        icon: const Icon(Icons.add),
        label: const Text('طلب شراء جديد'),
      ),
      body: list.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(error: '$e'),
        data: (reqs) {
          if (reqs.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Text(
                  'مفيش طلبات شراء لسه.\nدوس "طلب شراء جديد" واطلب اللي محتاجه.',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: reqs.length,
            itemBuilder: (c, i) => _RequestTile(reqs[i]),
          );
        },
      ),
    );
  }
}

class _RequestTile extends StatelessWidget {
  const _RequestTile(this.r);
  final PurchaseRequest r;

  @override
  Widget build(BuildContext context) {
    final names = r.items.map((i) => i.name).take(2).join('، ');
    final more = r.items.length > 2 ? ' +${r.items.length - 2}' : '';
    return Card(
      child: ListTile(
        onTap: () => showRequestDetails(context, r),
        title: Row(children: [
          Expanded(
            child: Text('${r.requestNumber}  •  $names$more',
                overflow: TextOverflow.ellipsis),
          ),
          const SizedBox(width: 6),
          PriorityChip(r.priority),
          const SizedBox(width: 6),
          RequestStatusChip(r.status),
        ]),
        subtitle: Text(
          r.createdAt == null ? '' : fmtDateTime(r.createdAt!),
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ),
    );
  }
}

/// Request details sheet shared by the technician (and reused for managers
/// in a later phase): items, photos, history timeline, and the actions the
/// signed-in user may take on this request.
Future<void> showRequestDetails(BuildContext context, PurchaseRequest r) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (c) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      maxChildSize: 0.95,
      builder: (c, scroll) => _RequestDetails(request: r, scroll: scroll),
    ),
  );
}

class _RequestDetails extends ConsumerWidget {
  const _RequestDetails({required this.request, required this.scroll});
  final PurchaseRequest request;
  final ScrollController scroll;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Live doc so the sheet reflects status changes immediately.
    final r = ref.watch(_oneProvider(request.id)).value ?? request;
    final images = ref.watch(_imagesProvider(request.id)).value ?? const {};
    final history = ref.watch(_historyProvider(request.id)).value ?? const [];
    final me = ref.watch(currentUserProvider).value;
    final mine = me != null && me.uid == r.byUid;
    final isMgr = me != null && (me.isAdmin || me.isStorekeeper);

    return ListView(controller: scroll, padding: const EdgeInsets.all(16), children: [
      Row(children: [
        Expanded(
          child: Text(r.requestNumber,
              style: Theme.of(context).textTheme.titleLarge),
        ),
        PriorityChip(r.priority),
        const SizedBox(width: 6),
        RequestStatusChip(r.status),
      ]),
      const SizedBox(height: 4),
      Text('بواسطة ${r.byName}'
          '${r.createdAt == null ? '' : '  •  ${fmtDateTime(r.createdAt!)}'}'),
      if (r.note.trim().isNotEmpty) ...[
        const SizedBox(height: 8),
        Text(r.note),
      ],
      if (r.supplier.isNotEmpty) ...[
        const SizedBox(height: 8),
        Text('المورد: ${r.supplier}'
            '${r.expectedDate == null ? '' : '  •  التسليم المتوقع: ${fmtDate(r.expectedDate!)}'}'),
      ],
      if (r.decisionNote.isNotEmpty) ...[
        const SizedBox(height: 8),
        Text('سبب الرفض: ${r.decisionNote}',
            style: const TextStyle(color: Colors.red)),
      ],
      const SizedBox(height: 16),
      Text('الأصناف (${r.items.length})',
          style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: 8),
      for (final i in r.items) _itemCard(context, i, images),
      const SizedBox(height: 16),
      Text('سجل الحالة', style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: 8),
      if (history.isEmpty) const Text('لسه مفيش سجل.'),
      for (final h in history)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(children: [
            Icon(Icons.circle, size: 8, color: requestStatusColor(h.status)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '${RequestStatus.label(h.status)} - ${h.byName}'
                '${h.note.isEmpty ? '' : ' (${h.note})'}',
              ),
            ),
            Text(h.at == null ? '' : fmtDateTime(h.at!),
                style: Theme.of(context).textTheme.bodySmall),
          ]),
        ),
      const SizedBox(height: 20),
      // Actions for the owner.
      if (mine && r.status == RequestStatus.submitted)
        Wrap(spacing: 8, runSpacing: 8, children: [
          FilledButton.tonalIcon(
            style: FilledButton.styleFrom(minimumSize: const Size(140, 44)),
            onPressed: () {
              Navigator.pop(context);
              context.push('/myrequests/new', extra: r);
            },
            icon: const Icon(Icons.edit_outlined),
            label: const Text('تعديل'),
          ),
          FilledButton.tonalIcon(
            style: FilledButton.styleFrom(
                minimumSize: const Size(140, 44),
                foregroundColor: Colors.red),
            onPressed: () => _cancel(context, ref, r),
            icon: const Icon(Icons.cancel_outlined),
            label: const Text('إلغاء الطلب'),
          ),
        ]),
      if (mine && r.status == RequestStatus.delivered)
        FilledButton.icon(
          onPressed: () => _confirmReceived(context, ref, r),
          icon: const Icon(Icons.check_circle_outline),
          label: const Text('تأكيد الاستلام'),
        ),
      // Actions for the manager (admin / storekeeper).
      if (isMgr && r.status == RequestStatus.submitted)
        Wrap(spacing: 8, runSpacing: 8, children: [
          FilledButton.tonalIcon(
            style: FilledButton.styleFrom(minimumSize: const Size(140, 44)),
            onPressed: () => _approve(context, ref, r),
            icon: const Icon(Icons.check_circle_outline),
            label: const Text('اعتماد'),
          ),
          FilledButton.tonalIcon(
            style: FilledButton.styleFrom(
                minimumSize: const Size(140, 44),
                foregroundColor: Colors.red),
            onPressed: () => _reject(context, ref, r),
            icon: const Icon(Icons.block),
            label: const Text('رفض'),
          ),
        ]),
      if (isMgr && r.status == RequestStatus.approved)
        FilledButton.icon(
          onPressed: () => _order(context, ref, r),
          icon: const Icon(Icons.local_shipping_outlined),
          label: const Text('اتطلب (تسجيل المورد)'),
        ),
      if (isMgr && r.status == RequestStatus.ordered)
        FilledButton.icon(
          onPressed: () => _deliver(context, ref, r),
          icon: const Icon(Icons.inventory_2_outlined),
          label: const Text('اتورد'),
        ),
      // Supplier-facing purchase order PDF (managers only; no prices inside).
      if (isMgr &&
          r.status != RequestStatus.rejected &&
          r.status != RequestStatus.cancelled)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: OutlinedButton.icon(
            onPressed: () => _shareOrder(context, r, images),
            icon: const Icon(Icons.picture_as_pdf_outlined),
            label: const Text('أمر الشراء PDF (للمورد)'),
          ),
        ),
    ]);
  }

  Future<void> _shareOrder(
  BuildContext context,
  PurchaseRequest r,
  Map<String, String> images,
) async {
  try {
    await sharePurchaseOrderPdf(r, images: images);
    if (context.mounted) showMsg(context, 'أمر الشراء اتجهز.');
  } catch (e) {
    if (context.mounted) showMsg(context, '$e', error: true);
  }
}

  Widget _itemCard(BuildContext context, RequestItem i, Map<String, String> images) {
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(i.name, style: const TextStyle(fontWeight: FontWeight.w600))),
            Text('${i.qty} ${i.unit}'),
          ]),
          if (i.note.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(i.note, style: Theme.of(context).textTheme.bodySmall),
            ),
          if (i.images.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: SizedBox(
                height: 72,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    for (final id in i.images)
                      if (images[id] != null)
                        Padding(
                          padding: const EdgeInsetsDirectional.only(end: 8),
                          child: GestureDetector(
                            onTap: () => _showImage(context, images[id]!),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: Image.memory(
                                base64Decode(images[id]!),
                                width: 72,
                                height: 72,
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                        ),
                  ],
                ),
              ),
            ),
        ]),
      ),
    );
  }

  void _showImage(BuildContext context, String b64) {
    showDialog(
      context: context,
      builder: (c) => Dialog(
        child: InteractiveViewer(child: Image.memory(base64Decode(b64))),
      ),
    );
  }

  Future<void> _cancel(BuildContext context, WidgetRef ref, PurchaseRequest r) async {
    final ok = await confirm(context,
        title: 'إلغاء الطلب',
        message: 'متأكد إنك عايز تلغي الطلب ${r.requestNumber}؟',
        action: 'إلغاء الطلب');
    if (!ok || !context.mounted) return;
    try {
      final me = ref.read(currentUserProvider).value!;
      await ref.read(purchaseRequestRepositoryProvider).cancel(me, r);
      if (context.mounted) {
        Navigator.pop(context);
        showMsg(context, 'اتلغى الطلب.');
      }
    } catch (e) {
      if (context.mounted) showMsg(context, '$e', error: true);
    }
  }

  Future<void> _approve(
      BuildContext context, WidgetRef ref, PurchaseRequest r) async {
    final ok = await confirm(context,
        title: 'اعتماد الطلب',
        message: 'اعتماد الطلب ${r.requestNumber}؟',
        action: 'اعتماد');
    if (!ok || !context.mounted) return;
    try {
      final me = ref.read(currentUserProvider).value!;
      await ref.read(purchaseRequestRepositoryProvider).approve(me, r);
      if (context.mounted) showMsg(context, 'اتعمل اعتماد للطلب.');
    } catch (e) {
      if (context.mounted) showMsg(context, '$e', error: true);
    }
  }

  Future<void> _reject(
      BuildContext context, WidgetRef ref, PurchaseRequest r) async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('رفض الطلب'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          maxLines: 2,
          decoration: const InputDecoration(
            labelText: 'سبب الرفض (إجباري)',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('تراجع')),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('رفض الطلب'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    try {
      final me = ref.read(currentUserProvider).value!;
      await ref
          .read(purchaseRequestRepositoryProvider)
          .reject(me, r, ctrl.text);
      if (context.mounted) showMsg(context, 'اترفض الطلب.');
    } catch (e) {
      if (context.mounted) showMsg(context, '$e', error: true);
    }
  }

  Future<void> _order(
      BuildContext context, WidgetRef ref, PurchaseRequest r) async {
    final sup = TextEditingController();
    DateTime? expected;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, setS) => AlertDialog(
          title: const Text('تسجيل الطلب من المورد'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
              controller: sup,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'اسم المورد',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () async {
                final d = await showDatePicker(
                  context: c,
                  initialDate: DateTime.now().add(const Duration(days: 3)),
                  firstDate: DateTime.now(),
                  lastDate: DateTime.now().add(const Duration(days: 365)),
                );
                if (d != null) setS(() => expected = d);
              },
              icon: const Icon(Icons.event),
              label: Text(expected == null
                  ? 'تاريخ التسليم المتوقع'
                  : fmtDate(expected!)),
            ),
          ]),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(c, false),
                child: const Text('تراجع')),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('اتطلب'),
            ),
          ],
        ),
      ),
    );
    if (ok != true || !context.mounted) return;
    if (expected == null) {
      showMsg(context, 'اختار تاريخ التسليم المتوقع.', error: true);
      return;
    }
    try {
      final me = ref.read(currentUserProvider).value!;
      await ref.read(purchaseRequestRepositoryProvider).markOrdered(
          me, r,
          supplier: sup.text, expectedDate: expected!);
      if (context.mounted) showMsg(context, 'اتسجل إن الطلب اتطلب من المورد.');
    } catch (e) {
      if (context.mounted) showMsg(context, '$e', error: true);
    }
  }

  Future<void> _deliver(
      BuildContext context, WidgetRef ref, PurchaseRequest r) async {
    final hasLinked = r.items.any((i) => i.linkedItemId != null);
    var inc = hasLinked;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, setS) => AlertDialog(
          title: const Text('تأكيد التوريد'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('الأصناف وصلت للمخزن؟'),
            if (hasLinked)
              CheckboxListTile(
                value: inc,
                onChanged: (v) => setS(() => inc = v ?? false),
                title: const Text('زوّد كمية الأصناف المربوطة في المخزون'),
                controlAffinity: ListTileControlAffinity.leading,
              ),
          ]),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(c, false),
                child: const Text('تراجع')),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('اتورد'),
            ),
          ],
        ),
      ),
    );
    if (ok != true || !context.mounted) return;
    try {
      final me = ref.read(currentUserProvider).value!;
      await ref
          .read(purchaseRequestRepositoryProvider)
          .markDelivered(me, r, incrementStock: hasLinked && inc);
      if (context.mounted) {
        showMsg(context, hasLinked && inc
            ? 'اتورد واتزاد المخزون.'
            : 'اتسجل إن الطلب اتورد.');
      }
    } catch (e) {
      if (context.mounted) showMsg(context, '$e', error: true);
    }
  }

  Future<void> _confirmReceived(
      BuildContext context, WidgetRef ref, PurchaseRequest r) async {
    final ok = await confirm(context,
        title: 'تأكيد الاستلام',
        message: 'استلمت الأصناف فعلاً؟',
        action: 'استلمت');
    if (!ok || !context.mounted) return;
    try {
      final me = ref.read(currentUserProvider).value!;
      await ref.read(purchaseRequestRepositoryProvider).confirmReceived(me, r);
      if (context.mounted) {
        Navigator.pop(context);
        showMsg(context, 'تمام، اتسجل إنك استلمت.');
      }
    } catch (e) {
      if (context.mounted) showMsg(context, '$e', error: true);
    }
  }
}

final _oneProvider =
    StreamProvider.family<PurchaseRequest, String>((ref, id) {
  return ref.watch(purchaseRequestRepositoryProvider).watchOne(id);
});

final _imagesProvider =
    StreamProvider.family<Map<String, String>, String>((ref, rid) {
  return ref.watch(purchaseRequestRepositoryProvider).watchImages(rid);
});

final _historyProvider =
    StreamProvider.family<List<HistoryEntry>, String>((ref, rid) {
  return ref.watch(purchaseRequestRepositoryProvider).watchHistory(rid);
});
