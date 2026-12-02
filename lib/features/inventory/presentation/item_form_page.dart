import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/constants.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/states.dart';
import '../../audit/data/audit_repository.dart';
import '../../auth/presentation/auth_providers.dart';
import '../data/inventory_repository.dart';
import '../domain/models.dart';
import 'inventory_providers.dart';

/// Add / edit an item (admin). Images are compressed before saving.
class ItemFormPage extends ConsumerStatefulWidget {
  const ItemFormPage({super.key, this.itemId});
  final String? itemId;
  @override
  ConsumerState<ItemFormPage> createState() => _ItemFormPageState();
}

class _ItemFormPageState extends ConsumerState<ItemFormPage> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _unit = TextEditingController(text: 'قطعة');
  final _qty = TextEditingController(text: '0');
  final _min = TextEditingController(text: '5');
  final _maxW = TextEditingController(text: '0');
  final _loc = TextEditingController();
  final _price = TextEditingController();
  String _trade = 'general';
  String _kind = 'consumable';
  bool _loaded = false;
  bool _busy = false;
  final List<ItemImage> _existing = [];
  final Set<String> _removed = {};
  final List<Uint8List> _added = [];

  int get _count => _existing.where((e) => !_removed.contains(e.id)).length + _added.length;

  void _load(Item item, List<ItemImage> imgs) {
    if (_loaded) return;
    _loaded = true;
    _name.text = item.name;
    _unit.text = item.unit;
    _qty.text = '${item.qty}';
    _min.text = '${item.minQty}';
    _maxW.text = '${item.maxWithdraw}';
    _loc.text = item.location;
    _price.text = item.unitPrice == null
        ? ''
        : (item.unitPrice! == item.unitPrice!.roundToDouble()
            ? item.unitPrice!.toStringAsFixed(0)
            : '${item.unitPrice}');
    _trade = item.trade;
    _kind = item.kind;
    final order = item.imageIds;
    _existing
      ..clear()
      ..addAll([...imgs]..sort((a, b) => order.indexOf(a.id).compareTo(order.indexOf(b.id))));
  }

  Future<void> _pick() async {
    final room = 4 - _count;
    if (room <= 0) {
      showMsg(context, 'الحد الأقصى 4 صور.', error: true);
      return;
    }
    try {
      final files = await ImagePicker().pickMultiImage(limit: room >= 2 ? room : null);
      for (final f in files.take(room)) {
        final raw = await f.readAsBytes();
        final small = await compressImage(raw);
        setState(() => _added.add(small));
      }
    } catch (e) {
      if (mounted) showMsg(context, 'تعذر اختيار الصورة: $e', error: true);
    }
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      final admin = ref.read(currentUserProvider).value!;
      final id = await ref.read(inventoryRepositoryProvider).saveItem(
            admin: admin,
            itemId: widget.itemId,
            name: _name.text,
            trade: _trade,
            unit: _unit.text,
            qty: int.parse(_qty.text.trim()),
            minQty: int.parse(_min.text.trim()),
            maxWithdraw: int.tryParse(_maxW.text.trim()) ?? 0,
            location: _loc.text,
            unitPrice: double.tryParse(_price.text.trim()),
            kind: _kind,
            newImages: _added,
            removeImageIds: _removed.toList(),
          );
      if (widget.itemId != null) {
        unawaited(ref.read(auditRepositoryProvider).log(admin,
            action: 'تعديل صنف',
            targetType: 'item',
            targetName: _name.text.trim()));
      }
      if (!mounted) return;
      showMsg(context, 'تم الحفظ.');
      context.go('/inventory/$id');
    } catch (e) {
      if (mounted) showMsg(context, '$e', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    for (final c in [_name, _unit, _qty, _min, _maxW, _loc, _price]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.itemId != null;
    Widget body() => _formBody(editing);
    return Scaffold(
      appBar: AppBar(
        leading: BackButton(
            onPressed: () => context.go(editing ? '/inventory/${widget.itemId}' : '/inventory')),
        title: Text(editing ? 'تعديل الصنف' : 'صنف جديد'),
      ),
      body: !editing
          ? body()
          : asyncBody(ref.watch(itemsProvider), (all) {
              final item = findItem(all, widget.itemId!);
              if (item == null) {
                return const MessageView(icon: Icons.search_off, title: 'الصنف مش موجود');
              }
              final imgs = ref.watch(itemImagesProvider(item.id));
              return imgs.when(
                loading: () => const LoadingView(),
                error: (e, _) => ErrorView(error: e),
                data: (list) {
                  _load(item, list);
                  return body();
                },
              );
            }),
    );
  }

  String? _intValidator(String? v, {bool allowZero = true}) {
    final n = int.tryParse((v ?? '').trim());
    if (n == null) return 'اكتب رقم صحيح';
    if (n < 0 || (!allowZero && n == 0)) return 'لازم رقم موجب';
    return null;
  }

  Widget _formBody(bool editing) {
    final t = Theme.of(context);
    final digits = [FilteringTextInputFormatter.digitsOnly];
    return PageBody(
      maxWidth: 700,
      child: Form(
        key: _form,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          TextFormField(
            controller: _name,
            decoration: const InputDecoration(labelText: 'اسم الصنف'),
            validator: (v) => (v ?? '').trim().isEmpty ? 'اكتب اسم الصنف' : null,
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _trade,
            decoration: const InputDecoration(labelText: 'المهنة'),
            items: [for (final e in kTrades.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
            onChanged: (v) => setState(() => _trade = v ?? 'general'),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _kind,
            decoration: const InputDecoration(labelText: 'نوع الصنف'),
            items: const [
              DropdownMenuItem(value: 'consumable', child: Text('مستهلك')),
              DropdownMenuItem(value: 'tool', child: Text('عدة (بتتتبع كعهدة)')),
            ],
            onChanged: (v) => setState(() => _kind = v ?? 'consumable'),
          ),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: TextFormField(
                controller: _unit,
                decoration: const InputDecoration(labelText: 'الوحدة (قطعة، متر، كيس...)'),
                validator: (v) => (v ?? '').trim().isEmpty ? 'اكتب الوحدة' : null,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextFormField(
                controller: _qty,
                enabled: !(ref.watch(currentUserProvider).value?.isStorekeeper ?? false) || widget.itemId == null,
                keyboardType: TextInputType.number,
                inputFormatters: digits,
                decoration: InputDecoration(
                    labelText: editing ? 'الكمية (تغييرها = تسوية)' : 'الكمية الافتتاحية',
                    helperText: editing && (ref.watch(currentUserProvider).value?.isStorekeeper ?? false)
                        ? 'تغيير الرصيد (تسوية) للمدير بس - استخدم توريد/سحب من صفحة الصنف'
                        : null),
                validator: _intValidator,
              ),
            ),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: TextFormField(
                controller: _min,
                keyboardType: TextInputType.number,
                inputFormatters: digits,
                decoration: const InputDecoration(labelText: 'حد التنبيه (الحد الأدنى)'),
                validator: _intValidator,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextFormField(
                controller: _loc,
                decoration: const InputDecoration(labelText: 'مكان التخزين (رف / عنبر)'),
              ),
            ),
          ]),
          const SizedBox(height: 12),
          TextFormField(
            controller: _maxW,
            keyboardType: TextInputType.number,
            inputFormatters: digits,
            decoration: const InputDecoration(
                labelText: 'حد السحب للفني في المرة الواحدة (0 = بدون حد)'),
            validator: _intValidator,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _price,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'سعر الوحدة (اختياري)'),
            validator: (v) {
              final t = (v ?? '').trim();
              if (t.isEmpty) return null;
              final n = double.tryParse(t);
              return n == null || n < 0 ? 'اكتب سعر صحيح' : null;
            },
          ),
          const SizedBox(height: 16),
          Row(children: [
            Text('الصور ($_count/4)', style: t.textTheme.titleSmall),
            const Spacer(),
            OutlinedButton.icon(
                onPressed: _busy ? null : _pick,
                icon: const Icon(Icons.add_photo_alternate_outlined),
                label: const Text('إضافة صور')),
          ]),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final e in _existing.where((e) => !_removed.contains(e.id)))
              _imgBox(base64Decode(e.base64), () => setState(() => _removed.add(e.id))),
            for (var i = 0; i < _added.length; i++)
              _imgBox(_added[i], () => setState(() => _added.removeAt(i))),
          ]),
          if (_count > 0)
            const Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text('الصور بتتضغط تلقائيًا قبل الحفظ.', style: TextStyle(fontSize: 12)),
            ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _busy ? null : _save,
            child: _busy
                ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('حفظ'),
          ),
        ]),
      ),
    );
  }

  Widget _imgBox(Uint8List bytes, VoidCallback onRemove) => Stack(children: [
        ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.memory(bytes, width: 96, height: 96, fit: BoxFit.cover)),
        PositionedDirectional(
          top: 2,
          end: 2,
          child: InkWell(
            onTap: onRemove,
            child: const CircleAvatar(
                radius: 12, backgroundColor: AppColors.scrim, child: Icon(Icons.close, size: 14, color: AppColors.onScrim)),
          ),
        ),
      ]);
}
