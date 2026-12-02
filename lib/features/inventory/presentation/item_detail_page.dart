import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import '../../projects/domain/models.dart';
import '../../quickout/presentation/qr_export.dart';
import '../../projects/presentation/project_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/format.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/states.dart';
import '../../auth/domain/app_user.dart';
import '../../audit/data/audit_repository.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../dashboard/presentation/dashboard_page.dart';
import '../domain/models.dart';
import 'inventory_providers.dart';

class ItemDetailPage extends ConsumerWidget {
  const ItemDetailPage({super.key, required this.itemId});
  final String itemId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider).value!;
    final items = ref.watch(itemsProvider);
    final moves = ref.watch(movementsProvider).value ?? const <Movement>[];
    return Scaffold(
      appBar: AppBar(
        leading: BackButton(onPressed: () => context.go('/inventory')),
        title: const Text('تفاصيل الصنف'),
        actions: [
          if (user.isAdmin)
            IconButton(
                tooltip: 'ملصق QR للصنف (PDF)',
                icon: const Icon(Icons.qr_code_2),
                onPressed: () async {
                  final it = ref.read(itemsProvider).value == null
                      ? null
                      : findItem(ref.read(itemsProvider).value!, itemId);
                  if (it == null) return;
                  try {
                    showMsg(context, 'بيتحمل ملف الـ QR...');
                    await saveItemsQrPdf([it]);
                  } catch (e) {
                    if (context.mounted) showMsg(context, 'فشل التصدير: \$e', error: true);
                  }
                }),
          if (user.isAdmin || user.isStorekeeper)
            IconButton(
                tooltip: 'تعديل',
                icon: const Icon(Icons.edit_outlined),
                onPressed: () => context.go('/inventory/$itemId/edit')),
          if (user.isAdmin)
            IconButton(
                tooltip: 'حذف',
                icon: const Icon(Icons.delete_outline),
                onPressed: () async {
                  final ok = await confirm(context,
                      title: 'حذف الصنف',
                      message: 'الصنف هيختفي من القوائم، لكن سجل حركاته هيفضل محفوظ. متأكد؟',
                      action: 'حذف',
                      danger: true);
                  if (!ok) return;
                  try {
                    await ref.read(inventoryRepositoryProvider).softDelete(itemId);
                    final it = findItem(
                        ref.read(itemsProvider).value ?? const [], itemId);
                    unawaited(ref.read(auditRepositoryProvider).log(user,
                        action: 'حذف صنف',
                        targetType: 'item',
                        targetName: it?.name ?? itemId));
                    if (context.mounted) {
                      showMsg(context, 'الصنف اتحذف.');
                      context.go('/inventory');
                    }
                  } catch (e) {
                    if (context.mounted) showMsg(context, '$e', error: true);
                  }
                }),
        ],
      ),
      body: asyncBody(items, (all) {
        final item = findItem(all, itemId);
        if (item == null) {
          return MessageView(
              icon: Icons.search_off,
              title: 'الصنف مش موجود',
              message: 'يمكن اتحذف أو مش من تخصصك.',
              actionLabel: 'رجوع للمخزون',
              onAction: () => context.go('/inventory'));
        }
        final history = moves.where((m) => m.itemId == itemId).toList();
        final historyCard = SectionCard(
          title: 'سجل حركات الصنف (${history.length})',
          child: history.isEmpty
              ? const Text('مفيش حركات لسه.')
              : Column(children: [for (final m in history.take(30)) MovementTile(m, dense: true)]),
        );
        final wide = MediaQuery.sizeOf(context).width >= 900;
        if (wide) {
          // Desktop: two columns (gallery + data | movement form + history).
          return PageBody(
            maxWidth: 1200,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  flex: 11,
                  child: Column(children: [
                    _Gallery(item),
                    const SizedBox(height: 12),
                    _Info(item),
                  ]),
                ),
                const SizedBox(width: 16),
                Expanded(
                  flex: 9,
                  child: Column(children: [
                    _MovementForm(item: item, user: user),
                    const SizedBox(height: 12),
                    historyCard,
                  ]),
                ),
              ]),
            ),
          );
        }
        return PageBody(
          maxWidth: 900,
          child: ListView(padding: const EdgeInsets.all(16), children: [
            _Gallery(item),
            const SizedBox(height: 12),
            _Info(item),
            const SizedBox(height: 12),
            _MovementForm(item: item, user: user),
            const SizedBox(height: 12),
            historyCard,
          ]),
        );
      },
          onRetry: () => ref.invalidate(itemsProvider),
          loading: const SkeletonCards(count: 3)),
    );
  }
}

class _Gallery extends ConsumerStatefulWidget {
  const _Gallery(this.item);
  final Item item;
  @override
  ConsumerState<_Gallery> createState() => _GalleryState();
}

class _GalleryState extends ConsumerState<_Gallery> {
  int _i = 0;
  @override
  Widget build(BuildContext context) {
    final imgs = ref.watch(itemImagesProvider(widget.item.id));
    return imgs.when(
      loading: () => const SkeletonBox(height: 220, radius: 16),
      error: (e, _) => SizedBox(height: 120, child: Center(child: Text('$e'))),
      data: (list) {
        // Keep the stored order of item.images.
        final order = widget.item.imageIds;
        final sorted = [...list]..sort((a, b) => order.indexOf(a.id).compareTo(order.indexOf(b.id)));
        if (sorted.isEmpty) {
          return Container(
            height: 160,
            decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(16)),
            child: Icon(tradeIcon(widget.item.trade), size: 56, color: Theme.of(context).colorScheme.outline),
          );
        }
        final idx = _i.clamp(0, sorted.length - 1);
        return Column(children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: SizedBox(
              height: 260,
              width: double.infinity,
              child: Image.memory(base64Decode(sorted[idx].base64), fit: BoxFit.cover, gaplessPlayback: true),
            ),
          ),
          if (sorted.length > 1)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                for (var k = 0; k < sorted.length; k++)
                  GestureDetector(
                    onTap: () => setState(() => _i = k),
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                              width: 2,
                              color: k == idx ? Theme.of(context).colorScheme.primary : Colors.transparent)),
                      child: ItemThumb(sorted[k].base64, size: 56, radius: 8),
                    ),
                  ),
              ]),
            ),
        ]);
      },
    );
  }
}

class _Info extends StatelessWidget {
  const _Info(this.item);
  final Item item;
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    Widget cell(String l, String v) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(children: [
            SizedBox(width: 110, child: Text(l, style: t.textTheme.bodySmall)),
            Expanded(child: Text(v, style: const TextStyle(fontWeight: FontWeight.w600))),
          ]),
        );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(item.name, style: t.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800))),
            StatusChip(item.status),
          ]),
          const SizedBox(height: 8),
          cell('الكمية', '${item.qty} ${item.unit}'),
          cell('الحد الأدنى', '${item.minQty} ${item.unit}'),
          cell('المهنة', tradeLabel(item.trade)),
          cell('مكان التخزين', item.location.isEmpty ? '-' : item.location),
          if (item.updatedAt != null) cell('آخر تحديث', fmtDateTime(item.updatedAt!)),
          const SizedBox(height: 8),
          StockBar(item),
        ]),
      ),
    );
  }
}

/// Live "remaining after this withdrawal / addition" hint under the qty field.
class _RemainingPreview extends StatelessWidget {
  const _RemainingPreview(
      {required this.item, required this.qtyText, required this.type});
  final Item item;
  final String qtyText;
  final MovementType type;
  @override
  Widget build(BuildContext context) {
    final n = int.tryParse(qtyText.trim());
    if (n == null || n <= 0) return const SizedBox.shrink();
    final t = Theme.of(context);
    final out = type == MovementType.out;
    final rest = out ? item.qty - n : item.qty + n;
    if (out && rest < 0) {
      return Align(
        alignment: AlignmentDirectional.centerStart,
        child: Text('الكمية دي أكتر من المتاح (${item.qty} ${item.unit})',
            style: t.textTheme.bodySmall?.copyWith(color: kColorOut, fontWeight: FontWeight.w700)),
      );
    }
    final warn = out && rest <= item.minQty;
    final c = warn ? kColorLow : t.colorScheme.onSurfaceVariant;
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(out ? Icons.remove_circle_outline : Icons.add_circle_outline, size: 16, color: c),
        const SizedBox(width: 4),
        Text(
          out ? 'المتبقي بعد السحب: $rest ${item.unit}' : 'الكمية بعد الإضافة: $rest ${item.unit}',
          style: t.textTheme.bodySmall?.copyWith(color: c, fontWeight: warn ? FontWeight.w700 : FontWeight.w500),
        ),
        if (warn)
          Text('  (هيوصل للحد الأدنى أو أقل)',
              style: t.textTheme.bodySmall?.copyWith(color: c)),
      ]),
    );
  }
}

class _MovementForm extends ConsumerStatefulWidget {
  const _MovementForm({required this.item, required this.user});
  final Item item;
  final AppUser user;
  @override
  ConsumerState<_MovementForm> createState() => _MovementFormState();
}

class _MovementFormState extends ConsumerState<_MovementForm> {
  final _form = GlobalKey<FormState>();
  final _qty = TextEditingController();
  final _projectKey = GlobalKey<ProjectFieldState>();
  final _project = TextEditingController();
  Project? _picked;
  final _note = TextEditingController();
  MovementType _type = MovementType.out;
  bool _busy = false;

  bool get _canOut => widget.user.isAdmin || widget.user.canRemove;
  bool get _canIn => widget.user.isAdmin || widget.user.canAdd;

  @override
  void initState() {
    super.initState();
    if (!_canOut && _canIn) _type = MovementType.inn;
    _qty.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _qty.dispose();
    _project.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    if (_type == MovementType.out && _picked == null) {
      showMsg(context, 'اختار المشروع الأول.', error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      await ref.read(inventoryRepositoryProvider).applyMovement(
            user: widget.user,
            itemId: widget.item.id,
            type: _type,
            qty: int.parse(_qty.text.trim()),
            project: _type == MovementType.out ? (_picked?.name ?? '') : _project.text,
            projectId: _type == MovementType.out ? (_picked?.id ?? '') : '',
            note: _note.text,
          );
      if (!mounted) return;
      showMsg(context, _type == MovementType.out ? 'تم السحب.' : 'تمت الإضافة.');
      _qty.clear();
      _project.clear();
      _projectKey.currentState?.clear();
      _picked = null;
      _note.clear();
    } catch (e) {
      if (mounted) showMsg(context, '$e', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_canOut && !_canIn) {
      return const Card(
          child: Padding(
              padding: EdgeInsets.all(16),
              child: Text('حسابك للعرض بس. مفيش صلاحية سحب أو إضافة.')));
    }
    return SectionCard(
      title: 'سحب أو إضافة',
      child: Form(
        key: _form,
        child: Column(children: [
          SegmentedButton<MovementType>(
            showSelectedIcon: false,
            segments: [
              if (_canOut) const ButtonSegment(value: MovementType.out, label: Text('سحب'), icon: Icon(Icons.remove)),
              if (_canIn) const ButtonSegment(value: MovementType.inn, label: Text('إضافة'), icon: Icon(Icons.add)),
            ],
            selected: {_type},
            onSelectionChanged: (s) => setState(() => _type = s.first),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _qty,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: InputDecoration(labelText: 'الكمية (${widget.item.unit})'),
            validator: (v) {
              final n = int.tryParse((v ?? '').trim());
              if (n == null || n <= 0) return 'اكتب كمية صحيحة أكبر من صفر';
              if (_type == MovementType.out && n > widget.item.qty) {
                return 'المتاح ${widget.item.qty} بس';
              }
              return null;
            },
          ),
          const SizedBox(height: 8),
          _RemainingPreview(item: widget.item, qtyText: _qty.text, type: _type),
          const SizedBox(height: 12),
          if (_type == MovementType.out)
            ProjectField(key: _projectKey, onChanged: (p) => _picked = p)
          else
            TextFormField(
              controller: _project,
              decoration: const InputDecoration(labelText: 'المورد / ملاحظة المصدر (اختياري)'),
            ),
          const SizedBox(height: 12),
          TextFormField(controller: _note, decoration: const InputDecoration(labelText: 'ملاحظة (اختياري)')),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _busy ? null : _submit,
            child: _busy
                ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2))
                : Text(_type == MovementType.out ? 'تأكيد السحب' : 'تأكيد الإضافة'),
          ),
        ]),
      ),
    );
  }
}
