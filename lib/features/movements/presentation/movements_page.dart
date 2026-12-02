import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants.dart';
import '../../../core/export/export_service.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/states.dart';
import '../../dashboard/presentation/dashboard_page.dart';
import '../../inventory/domain/models.dart';
import '../../inventory/presentation/inventory_providers.dart';

ExportTable movementsTable(String title, List<Movement> list) => ExportTable(
      title,
      const ['التاريخ', 'الصنف', 'المهنة', 'النوع', 'الكمية', 'قبل', 'بعد', 'المستخدم', 'المشروع', 'ملاحظة'],
      [
        for (final m in list)
          [
            fmtDateTime(m.ts),
            m.itemName,
            tradeLabel(m.trade),
            m.type.label,
            '${m.qty}',
            '${m.before}',
            '${m.after}',
            m.byName,
            m.project,
            m.note,
          ]
      ],
    );

/// Desktop table header for the movements ledger.
class _MovementTableHeader extends StatelessWidget {
  const _MovementTableHeader();
  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context)
        .textTheme
        .bodySmall
        ?.copyWith(fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.onSurfaceVariant);
    return Container(
      color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(children: [
        Expanded(flex: 3, child: Text('الصنف', style: s)),
        Expanded(flex: 2, child: Text('النوع', style: s)),
        Expanded(flex: 1, child: Text('الكمية', style: s)),
        Expanded(flex: 2, child: Text('المستخدم', style: s)),
        Expanded(flex: 2, child: Text('المشروع', style: s)),
        Expanded(flex: 2, child: Text('التاريخ', style: s)),
      ]),
    );
  }
}

/// One desktop table row; tapping opens the item.
class _MovementTableRow extends StatelessWidget {
  const _MovementTableRow(this.m);
  final Movement m;
  @override
  Widget build(BuildContext context) {
    final c = movementColor(m.type);
    final sign = m.type == MovementType.inn
        ? '+'
        : m.type == MovementType.out
            ? '-'
            : (m.after >= m.before ? '+' : '-');
    return InkWell(
      onTap: () => context.go('/inventory/${m.itemId}'),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
            border: Border(
                top: BorderSide(color: Theme.of(context).dividerColor))),
        child: Row(children: [
          Expanded(
              flex: 3,
              child: Text(m.itemName,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600))),
          Expanded(
              flex: 2,
              child: Row(children: [
                Icon(movementIcon(m.type), size: 16, color: c),
                const SizedBox(width: 4),
                Text(m.type.label, style: TextStyle(color: c, fontSize: 13)),
              ])),
          Expanded(
              flex: 1,
              child: Text('$sign${m.qty}',
                  style: TextStyle(color: c, fontWeight: FontWeight.w800))),
          Expanded(flex: 2, child: Text(m.byName, overflow: TextOverflow.ellipsis)),
          Expanded(
              flex: 2,
              child: Text(m.project.isEmpty ? '-' : m.project,
                  overflow: TextOverflow.ellipsis)),
          Expanded(
              flex: 2,
              child: Text(fmtDateTime(m.ts),
                  style: Theme.of(context).textTheme.bodySmall)),
        ]),
      ),
    );
  }
}

/// Full ledger with filters and Excel / PDF export.
class MovementsPage extends ConsumerStatefulWidget {
  const MovementsPage({super.key});
  @override
  ConsumerState<MovementsPage> createState() => _MovementsPageState();
}

class _MovementsPageState extends ConsumerState<MovementsPage> {
  MovementType? _type;
  String? _trade;
  String _q = '';
  DateTimeRange? _range;
  int _shown = 100;

  List<Movement> _filter(List<Movement> all) => all.where((m) {
        if (_type != null && m.type != _type) return false;
        if (_trade != null && m.trade != _trade) return false;
        if (_range != null) {
          final end = _range!.end.add(const Duration(days: 1));
          if (m.ts.isBefore(_range!.start) || !m.ts.isBefore(end)) return false;
        }
        if (_q.isNotEmpty) {
          final s = '${m.itemName} ${m.project} ${m.byName} ${m.note}'.toLowerCase();
          if (!s.contains(_q.toLowerCase())) return false;
        }
        return true;
      }).toList();

  Future<void> _export(List<Movement> list, bool pdf) async {
    try {
      final t = movementsTable('سجل الحركات', list);
      final name = 'movements_${DateTime.now().millisecondsSinceEpoch}';
      if (pdf) {
        await ExportService.savePdf(name, kAppName, [t]);
      } else {
        await ExportService.saveExcel(name, [t]);
      }
      if (mounted) showMsg(context, 'تم التصدير (${list.length} حركة).');
    } catch (e) {
      if (mounted) showMsg(context, 'فشل التصدير: $e', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final moves = ref.watch(movementsProvider);
    return asyncBody(moves, (all) {
      final list = _filter(all);
      return PageBody(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Column(children: [
              TextField(
                decoration: const InputDecoration(
                    hintText: 'ابحث: صنف، مشروع، فني، ملاحظة',
                    prefixIcon: Icon(Icons.search),
                    isDense: true),
                onChanged: (v) => setState(() => _q = v.trim()),
              ),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(children: [
                  _drop<MovementType?>('النوع', _type, [
                    const DropdownMenuItem(value: null, child: Text('الكل')),
                    for (final t in MovementType.values) DropdownMenuItem(value: t, child: Text(t.label)),
                  ], (v) => setState(() => _type = v)),
                  _drop<String?>('المهنة', _trade, [
                    const DropdownMenuItem(value: null, child: Text('كل المهن')),
                    for (final e in kTrades.entries) DropdownMenuItem(value: e.key, child: Text(e.value)),
                  ], (v) => setState(() => _trade = v)),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.date_range),
                    label: Text(_range == null
                        ? 'الفترة'
                        : '${fmtDate(_range!.start)} - ${fmtDate(_range!.end)}'),
                    onPressed: () async {
                      final r = await showDateRangePicker(
                          context: context,
                          firstDate: DateTime.now().subtract(const Duration(days: 800)),
                          lastDate: DateTime.now().add(const Duration(days: 1)),
                          initialDateRange: _range);
                      if (r != null) setState(() => _range = r);
                    },
                  ),
                  if (_range != null)
                    IconButton(
                        tooltip: 'مسح الفترة',
                        onPressed: () => setState(() => _range = null),
                        icon: const Icon(Icons.close)),
                  const SizedBox(width: 8),
                  FilledButton.tonalIcon(
                    style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
                    onPressed: list.isEmpty ? null : () => _export(list, false),
                    icon: const Icon(Icons.table_chart_outlined),
                    label: const Text('Excel'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.tonalIcon(
                    style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
                    onPressed: list.isEmpty ? null : () => _export(list, true),
                    icon: const Icon(Icons.picture_as_pdf_outlined),
                    label: const Text('PDF'),
                  ),
                ]),
              ),
            ]),
          ),
          Expanded(
            child: all.isEmpty
                ? const MessageView(icon: Icons.swap_vert, title: 'مفيش حركات لسه', message: 'أي سحب أو إضافة هيظهر هنا.')
                : list.isEmpty
                    ? const MessageView(icon: Icons.search_off, title: 'مفيش نتايج', message: 'غير الفلاتر.')
                    : LayoutBuilder(builder: (c, b) {
                        final header = Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Text('${list.length} حركة', style: Theme.of(context).textTheme.bodySmall),
                        );
                        final more = list.length > _shown
                            ? TextButton(
                                onPressed: () => setState(() => _shown += 100),
                                child: const Text('عرض المزيد'))
                            : null;
                        // Desktop: a real table. Mobile: the same list as before.
                        if (b.maxWidth >= 900) {
                          return ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
                            header,
                            Card(
                              clipBehavior: Clip.antiAlias,
                              child: Column(children: [
                                const _MovementTableHeader(),
                                for (final m in list.take(_shown)) _MovementTableRow(m),
                              ]),
                            ),
                            ?more,
                          ]);
                        }
                        return ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
                          header,
                          for (final m in list.take(_shown)) MovementTile(m),
                          ?more,
                        ]);
                      }),
          ),
        ]),
      );
    },
        onRetry: () => ref.invalidate(movementsProvider),
        loading: Column(children: const [
          SizedBox(height: 80),
          Expanded(child: SkeletonList(dense: true, count: 10)),
        ]));
  }

  Widget _drop<T>(String label, T value, List<DropdownMenuItem<T>> items, ValueChanged<T?> on) =>
      Padding(
        padding: const EdgeInsetsDirectional.only(end: 8),
        child: SizedBox(
          width: 140,
          child: DropdownButtonFormField<T>(
            initialValue: value,
            isExpanded: true,
            decoration: InputDecoration(labelText: label, isDense: true),
            items: items,
            onChanged: on,
          ),
        ),
      );
}
