
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/widgets/common.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../inventory/data/inventory_repository.dart';
import '../../inventory/domain/models.dart';
import '../../inventory/presentation/inventory_providers.dart';
import '../data/purchase_request_repository.dart';
import '../domain/purchase_request.dart';

class _DraftItem {
  _DraftItem({
    this.name = '',
    this.unit = '',
    this.qty = 1,
    this.note = '',
    this.linkedItemId,
    this.keepImageIds = const [],
    List<Uint8List>? newImages,
  }) : newImages = newImages ?? [];

  String name;
  String unit;
  int qty;
  String note;
  String? linkedItemId;
  List<String> keepImageIds;
  List<Uint8List> newImages;
}

/// Technician: create a purchase request, or edit one still in "مطلوب".
class NewRequestPage extends ConsumerStatefulWidget {
  const NewRequestPage({super.key, this.existing});
  final PurchaseRequest? existing;

  @override
  ConsumerState<NewRequestPage> createState() => _NewRequestPageState();
}

class _NewRequestPageState extends ConsumerState<NewRequestPage> {
  final _note = TextEditingController();
  final _items = <_DraftItem>[];
  String _priority = RequestPriority.normal;
  bool _busy = false;

  bool get _editing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    if (e != null) {
      _priority = e.priority;
      _note.text = e.note;
      _items.addAll([
        for (final i in e.items)
          _DraftItem(
            name: i.name,
            unit: i.unit,
            qty: i.qty,
            note: i.note,
            linkedItemId: i.linkedItemId,
            keepImageIds: i.images,
          ),
      ]);
    }
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _addItem() async {
    final d = await showDialog<_DraftItem>(
      context: context,
      builder: (c) => _ItemDialog(allowPhotos: !_editing),
    );
    if (d != null) setState(() => _items.add(d));
  }

  Future<void> _submit() async {
    if (_items.isEmpty) {
      showMsg(context, 'ضيف صنف واحد على الأقل.', error: true);
      return;
    }
    final names = _items.map((i) => i.name.trim()).toSet();
    if (names.length != _items.length) {
      showMsg(context, 'في أصناف متكررة بنفس الاسم - عدل الأسماء أو دمجها.',
          error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      final me = ref.read(currentUserProvider).value!;
      final repo = ref.read(purchaseRequestRepositoryProvider);
      final items = [
        for (final i in _items)
          RequestItem(
            name: i.name,
            unit: i.unit,
            qty: i.qty,
            note: i.note,
            images: i.keepImageIds,
            linkedItemId: i.linkedItemId,
          ),
      ];
      if (_editing) {
        await repo.editDraft(
          user: me,
          r: widget.existing!,
          priority: _priority,
          note: _note.text,
          items: items,
        );
      } else {
        await repo.create(
          user: me,
          priority: _priority,
          note: _note.text,
          items: items,
          imagesByItem: {
            for (final i in _items)
              if (i.newImages.isNotEmpty) i.name: i.newImages,
          },
        );
      }
      if (mounted) {
        context.pop();
        showMsg(context,
            _editing ? 'اتعدل الطلب.' : 'اتبعت الطلب. هيوصلك الرد هنا.');
      }
    } catch (e) {
      if (mounted) showMsg(context, '$e', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
          title: Text(_editing ? 'تعديل الطلب' : 'طلب شراء جديد')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Text('الأولوية', style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        SegmentedButton<String>(
          segments: const [
            ButtonSegment(value: RequestPriority.normal, label: Text('عادي')),
            ButtonSegment(
                value: RequestPriority.urgent,
                label: Text('مستعجل'),
                icon: Icon(Icons.priority_high)),
          ],
          selected: {_priority},
          onSelectionChanged: (s) => setState(() => _priority = s.first),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _note,
          maxLines: 2,
          decoration: const InputDecoration(
            labelText: 'ملاحظة عامة (اختياري)',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(
            child: Text('الأصناف المطلوبة (${_items.length})',
                style: Theme.of(context).textTheme.titleMedium),
          ),
          FilledButton.tonalIcon(
            style: FilledButton.styleFrom(minimumSize: const Size(130, 44)),
            onPressed: _addItem,
            icon: const Icon(Icons.add),
            label: const Text('ضيف صنف'),
          ),
        ]),
        const SizedBox(height: 8),
        if (_items.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: Text('لسه مفيش أصناف. دوس "ضيف صنف".')),
            ),
          ),
        for (var idx = 0; idx < _items.length; idx++)
          Card(
            margin: const EdgeInsets.symmetric(vertical: 4),
            child: ListTile(
              title: Text(_items[idx].name),
              subtitle: Text(
                '${_items[idx].qty} ${_items[idx].unit}'
                '${_items[idx].note.isEmpty ? '' : '  •  ${_items[idx].note}'}'
                '${_items[idx].linkedItemId == null ? '' : '  •  مربوط بصنف موجود'}'
                '${_items[idx].keepImageIds.isEmpty && _items[idx].newImages.isEmpty ? '' : '  •  📷'}',
              ),
              trailing: IconButton(
                icon: const Icon(Icons.delete_outline),
                onPressed: () => setState(() => _items.removeAt(idx)),
              ),
            ),
          ),
        const SizedBox(height: 24),
        FilledButton.icon(
          onPressed: _busy ? null : _submit,
          icon: const Icon(Icons.send),
          label: Text(_busy
              ? 'بيبعت...'
              : _editing
                  ? 'حفظ التعديل'
                  : 'إرسال الطلب'),
        ),
      ]),
    );
  }
}

class _ItemDialog extends ConsumerStatefulWidget {
  const _ItemDialog({required this.allowPhotos});
  final bool allowPhotos;

  @override
  ConsumerState<_ItemDialog> createState() => _ItemDialogState();
}

class _ItemDialogState extends ConsumerState<_ItemDialog> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _unit = TextEditingController();
  final _qty = TextEditingController(text: '1');
  final _note = TextEditingController();
  final _images = <Uint8List>[];
  String? _linkedItemId;

  @override
  void dispose() {
    _name.dispose();
    _unit.dispose();
    _qty.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickFromStock() async {
    final item = await showModalBottomSheet<Item>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (c) => const _StockPickSheet(),
    );
    if (item != null) {
      setState(() {
        _linkedItemId = item.id;
        _name.text = item.name;
        _unit.text = item.unit;
      });
    }
  }

  Future<void> _pickImages() async {
    final room = 3 - _images.length;
    if (room <= 0) {
      showMsg(context, 'الحد الأقصى 3 صور للصنف.', error: true);
      return;
    }
    try {
      final files =
          await ImagePicker().pickMultiImage(limit: room >= 2 ? room : null);
      for (final f in files.take(room)) {
        final raw = await f.readAsBytes();
        final small = await compressImage(raw);
        setState(() => _images.add(small));
      }
    } catch (e) {
      if (mounted) showMsg(context, 'تعذر اختيار الصورة: $e', error: true);
    }
  }

  void _save() {
    if (!_form.currentState!.validate()) return;
    Navigator.pop(
      context,
      _DraftItem(
        name: _name.text.trim(),
        unit: _unit.text.trim(),
        qty: int.parse(_qty.text.trim()),
        note: _note.text.trim(),
        linkedItemId: _linkedItemId,
        newImages: _images,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('صنف مطلوب'),
      content: SizedBox(
        width: 420,
        child: Form(
          key: _form,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextFormField(
                controller: _name,
                decoration: const InputDecoration(
                    labelText: 'اسم الصنف', border: OutlineInputBorder()),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'اكتب اسم الصنف' : null,
              ),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(
                  child: TextFormField(
                    controller: _qty,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(
                        labelText: 'الكمية', border: OutlineInputBorder()),
                    validator: (v) {
                      final n = int.tryParse(v ?? '');
                      return (n == null || n <= 0) ? 'كمية صحيحة' : null;
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextFormField(
                    controller: _unit,
                    decoration: const InputDecoration(
                        labelText: 'الوحدة', border: OutlineInputBorder(),
                        hintText: 'متر / قطعة / كرتونة'),
                    validator: (v) =>
                        (v == null || v.trim().isEmpty) ? 'اكتب الوحدة' : null,
                  ),
                ),
              ]),
              const SizedBox(height: 10),
              TextFormField(
                controller: _note,
                decoration: const InputDecoration(
                    labelText: 'مواصفات / ملاحظة (اختياري)',
                    border: OutlineInputBorder()),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: _pickFromStock,
                icon: const Icon(Icons.link),
                label: Text(_linkedItemId == null
                    ? 'اربط بصنف موجود (اختياري)'
                    : 'مربوط بصنف موجود ✓'),
              ),
              if (widget.allowPhotos) ...[
                const SizedBox(height: 10),
                Row(children: [
                  const Expanded(child: Text('صور توضيحية (حد أقصى 3)')),
                  IconButton.outlined(
                    onPressed: _pickImages,
                    icon: const Icon(Icons.add_a_photo_outlined),
                  ),
                ]),
                if (_images.isNotEmpty)
                  SizedBox(
                    height: 64,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: [
                        for (var i = 0; i < _images.length; i++)
                          Padding(
                            padding: const EdgeInsetsDirectional.only(end: 8),
                            child: Stack(children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: Image.memory(_images[i],
                                    width: 64, height: 64, fit: BoxFit.cover),
                              ),
                              PositionedDirectional(
                                top: 0,
                                end: 0,
                                child: GestureDetector(
                                  onTap: () =>
                                      setState(() => _images.removeAt(i)),
                                  child: const CircleAvatar(
                                    radius: 10,
                                    child: Icon(Icons.close, size: 12),
                                  ),
                                ),
                              ),
                            ]),
                          ),
                      ],
                    ),
                  ),
              ],
            ]),
          ),
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('إلغاء')),
        FilledButton(onPressed: _save, child: const Text('ضيف')),
      ],
    );
  }
}

/// Bottom sheet to pick an existing stock item to link the request line to.
class _StockPickSheet extends ConsumerStatefulWidget {
  const _StockPickSheet();

  @override
  ConsumerState<_StockPickSheet> createState() => _StockPickSheetState();
}

class _StockPickSheetState extends ConsumerState<_StockPickSheet> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(currentUserProvider).value;
    if (me == null) return const SizedBox.shrink();
    final items = ref.watch(_itemsProvider(me)).value ?? const [];
    final shown = _q.isEmpty
        ? items
        : items.where((i) => i.name.contains(_q)).toList();
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.viewInsetsOf(context).bottom,
        left: 16,
        right: 16,
        top: 8,
      ),
      child: SizedBox(
        height: 480,
        child: Column(children: [
          TextField(
            autofocus: true,
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'دوّر على صنف...',
              border: OutlineInputBorder(),
            ),
            onChanged: (v) => setState(() => _q = v.trim()),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: ListView(children: [
              for (final i in shown.take(50))
                ListTile(
                  dense: true,
                  title: Text(i.name),
                  subtitle: Text('${i.trade}  •  متوفر ${i.qty} ${i.unit}'),
                  onTap: () => Navigator.pop(context, i),
                ),
              if (shown.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: Text('مفيش صنف بالاسم ده.')),
                ),
            ]),
          ),
        ]),
      ),
    );
  }
}

final _itemsProvider = StreamProvider.family<List<Item>, dynamic>((ref, me) {
  return ref.watch(inventoryRepositoryProvider).watchItems(me);
});
