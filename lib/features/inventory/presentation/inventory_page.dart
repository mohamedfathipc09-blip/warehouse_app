import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../quickout/presentation/qr_export.dart';

import '../../../core/constants.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/states.dart';
import '../../auth/presentation/auth_providers.dart';
import '../domain/models.dart';
import 'inventory_providers.dart';

enum _Sort { name, qtyAsc, qtyDesc, recent }

class InventoryPage extends ConsumerStatefulWidget {
  const InventoryPage({super.key});
  @override
  ConsumerState<InventoryPage> createState() => _InventoryPageState();
}

class _InventoryPageState extends ConsumerState<InventoryPage> {
  String _q = '';
  String? _trade;
  StockStatus? _status;
  String? _location;
  _Sort _sort = _Sort.name;
  bool _grid = true;

  List<Item> _filtered([List<Item>? all]) {
    return (all ?? ref.read(itemsProvider).value ?? const <Item>[]).where((i) {
      if (_q.isNotEmpty && !i.name.toLowerCase().contains(_q.toLowerCase())) {
        return false;
      }
      if (_trade != null && i.trade != _trade) return false;
      if (_status != null && i.status != _status) return false;
      if (_location != null && i.location != _location) return false;
      return true;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider).value!;
    final items = ref.watch(itemsProvider);
    return Scaffold(
      floatingActionButton: (user.isAdmin || user.isStorekeeper)
          ? FloatingActionButton.extended(
              onPressed: () => context.go('/inventory/new'),
              icon: const Icon(Icons.add),
              label: const Text('صنف جديد'))
          : null,
      body: asyncBody(
        items,
        (all) {
          final locations = {
            for (final i in all)
              if (i.location.isNotEmpty) i.location
          }.toList()
            ..sort();
          var list = _filtered(all);
          switch (_sort) {
            case _Sort.name:
              list.sort((a, b) => a.name.compareTo(b.name));
            case _Sort.qtyAsc:
              list.sort((a, b) => a.qty.compareTo(b.qty));
            case _Sort.qtyDesc:
              list.sort((a, b) => b.qty.compareTo(a.qty));
            case _Sort.recent:
              list.sort((a, b) => (b.updatedAt ?? DateTime(2000))
                  .compareTo(a.updatedAt ?? DateTime(2000)));
          }
          return PageBody(
            child: Column(children: [
              _filters(
                  user.isAdmin || user.isStorekeeper, locations, user.trades),
              Expanded(
                child: all.isEmpty
                    ? MessageView(
                        icon: Icons.inventory_2_outlined,
                        title: 'المخزون فاضي',
                        message: (user.isAdmin || user.isStorekeeper)
                            ? 'ضيف أول صنف بالزرار تحت.'
                            : 'مفيش أصناف في تخصصك لسه.')
                    : list.isEmpty
                        ? const MessageView(
                            icon: Icons.search_off,
                            title: 'مفيش نتايج',
                            message: 'جرب تغير البحث أو الفلتر.')
                        : (_grid ? _gridView(list) : _listView(list)),
              ),
            ]),
          );
        },
        onRetry: () => ref.invalidate(itemsProvider),
        loading: Column(children: [
          const SizedBox(height: 70),
          Expanded(child: _grid ? const SkeletonGrid() : const SkeletonList()),
        ]),
      ),
    );
  }

  Widget _filters(bool admin, List<String> locations, List<String> myTrades) {
    final trades =
        kTrades.entries.where((e) => admin || myTrades.contains(e.key));
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Column(children: [
        Row(children: [
          Expanded(
            child: TextField(
              decoration: const InputDecoration(
                  hintText: 'ابحث باسم الصنف',
                  prefixIcon: Icon(Icons.search),
                  isDense: true),
              onChanged: (v) => setState(() => _q = v.trim()),
            ),
          ),
          const SizedBox(width: 8),
          IconButton.filledTonal(
              tooltip: 'مسح QR',
              onPressed: () async {
                final id = await context.push<String>('/scan');
                if (id != null && mounted) context.go('/inventory/$id');
              },
              icon: const Icon(Icons.qr_code_scanner)),
          if (admin) ...[
            const SizedBox(width: 8),
            IconButton.filledTonal(
                tooltip: 'تصدير QR للأصناف (PDF)',
                onPressed: () async {
                  try {
                    final list = _filtered();
                    if (list.isEmpty) {
                      showMsg(context, 'مفيش أصناف في العرض الحالي.',
                          error: true);
                      return;
                    }
                    showMsg(context, 'بيتحمل ملف الـ QR...');
                    await saveItemsQrPdf(list);
                  } catch (e) {
                    if (mounted) {
                      showMsg(context, 'فشل التصدير: $e', error: true);
                    }
                  }
                },
                icon: const Icon(Icons.qr_code_2)),
          ],
          const SizedBox(width: 8),
          IconButton.filledTonal(
              tooltip: _grid ? 'عرض قائمة' : 'عرض شبكة',
              onPressed: () => setState(() => _grid = !_grid),
              icon: Icon(_grid ? Icons.view_list : Icons.grid_view)),
        ]),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            _drop<String?>('المهنة', _trade, [
              const DropdownMenuItem(value: null, child: Text('كل المهن')),
              for (final e in trades)
                DropdownMenuItem(value: e.key, child: Text(e.value)),
            ], (v) => setState(() => _trade = v)),
            _drop<StockStatus?>('الحالة', _status, [
              const DropdownMenuItem(value: null, child: Text('كل الحالات')),
              for (final s in StockStatus.values)
                DropdownMenuItem(value: s, child: Text(statusLabel(s))),
            ], (v) => setState(() => _status = v)),
            _drop<String?>('المكان', _location, [
              const DropdownMenuItem(value: null, child: Text('كل الأماكن')),
              for (final l in locations)
                DropdownMenuItem(value: l, child: Text(l)),
            ], (v) => setState(() => _location = v)),
            _drop<_Sort>('الترتيب', _sort, const [
              DropdownMenuItem(value: _Sort.name, child: Text('الاسم')),
              DropdownMenuItem(value: _Sort.qtyAsc, child: Text('الكمية: الأقل')),
              DropdownMenuItem(
                  value: _Sort.qtyDesc, child: Text('الكمية: الأكتر')),
              DropdownMenuItem(value: _Sort.recent, child: Text('آخر تحديث')),
            ], (v) => setState(() => _sort = v ?? _Sort.name)),
          ]),
        ),
      ]),
    );
  }

  Widget _drop<T>(String label, T value, List<DropdownMenuItem<T>> items,
          ValueChanged<T?> on) =>
      Padding(
        padding: const EdgeInsetsDirectional.only(end: 8),
        child: SizedBox(
          width: 150,
          child: DropdownButtonFormField<T>(
            initialValue: value,
            isExpanded: true,
            decoration: InputDecoration(labelText: label, isDense: true),
            items: items,
            onChanged: on,
          ),
        ),
      );

  Widget _gridView(List<Item> list) => GridView.builder(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 240,
            mainAxisExtent: 295,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12),
        itemCount: list.length,
        itemBuilder: (c, i) {
          final it = list[i];
          return Card(
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => context.go('/inventory/${it.id}'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    height: 140,
                    color: Theme.of(context).colorScheme.surfaceContainerLowest,
                    padding: const EdgeInsets.all(8),
                    child: Center(
                      child: ItemThumb(
                        it.thumb,
                        size: 124,
                        radius: 10,
                        trade: it.trade,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            it.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          Text(tradeLabel(it.trade),
                              style: Theme.of(context).textTheme.bodySmall),
                          const Spacer(),
                          Row(children: [
                            Expanded(
                                child: Text('${it.qty} ${it.unit}',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w700))),
                            StatusChip(it.status),
                          ]),
                          const SizedBox(height: 6),
                          StockBar(it),
                          const SizedBox(height: 2),
                          Text('الحد الأدنى ${it.minQty}',
                              style: Theme.of(context).textTheme.bodySmall),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );

  Widget _listView(List<Item> list) => ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
        itemCount: list.length,
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (c, i) {
          final it = list[i];
          return Card(
            child: ListTile(
              onTap: () => context.go('/inventory/${it.id}'),
              leading: ItemThumb(it.thumb, size: 52, trade: it.trade),
              title: Text(it.name),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                        '${tradeLabel(it.trade)}${it.location.isEmpty ? '' : '  •  ${it.location}'}'),
                    const SizedBox(height: 4),
                    StockBar(it),
                  ],
                ),
              ),
              trailing: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text('${it.qty} ${it.unit}',
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  StatusChip(it.status),
                ],
              ),
            ),
          );
        },
      );
}