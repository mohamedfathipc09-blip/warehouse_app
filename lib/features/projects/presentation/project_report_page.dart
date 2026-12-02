import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants.dart';
import '../../../core/export/export_service.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/states.dart';
import '../../inventory/domain/models.dart';
import '../../inventory/presentation/inventory_providers.dart';
import '../domain/models.dart';
import 'projects_providers.dart';

/// Per-project report: what was withdrawn for this project, with cost when
/// the item has a unit price. Exports to Excel / PDF.
class ProjectReportPage extends ConsumerWidget {
  const ProjectReportPage({super.key, required this.projectId});
  final String projectId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final project = ref.watch(projectProvider(projectId));
    final moves = ref.watch(movementsProvider);
    final items = ref.watch(itemsProvider);
    if (project == null) {
      return const PageBody(
          child: Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator())));
    }
    return asyncBody(
      moves,
      (ms) => asyncBody(
        items,
        (its) => _ReportBody(project: project, moves: ms, items: its),
        loading: const SkeletonList(),
      ),
      loading: const SkeletonList(),
    );
  }
}

class _Line {
  _Line(this.itemId, this.name, this.trade, this.unit);
  final String itemId;
  final String name;
  final String trade;
  String unit;
  int qty = 0;
  double? price; // last known unit price (movement snapshot or item)
  double? get cost => price == null ? null : qty * price!;
}

class _ReportBody extends ConsumerWidget {
  const _ReportBody(
      {required this.project, required this.moves, required this.items});
  final Project project;
  final List<Movement> moves;
  final List<Item> items;

  /// Withdrawals for this project: matched by projectId, or by the project
  /// name for older movements written before projects existed.
  List<Movement> get _outs => moves
      .where((m) =>
          m.type == MovementType.out &&
          (m.projectId == project.id ||
              (m.projectId.isEmpty && m.project.trim() == project.name.trim())))
      .toList();

  List<_Line> _lines() {
    final byItem = <String, _Line>{};
    for (final m in _outs) {
      final l = byItem.putIfAbsent(
          m.itemId, () => _Line(m.itemId, m.itemName, m.trade, ''));
      l.qty += m.qty;
      final snap = m.unitPrice ??
          findItem(items, m.itemId)?.unitPrice;
      if (snap != null) {
        l.price = snap;
        final it = findItem(items, m.itemId);
        l.unit = it?.unit ?? l.unit;
      }
      final it = findItem(items, m.itemId);
      if (it != null) l.unit = it.unit;
    }
    final l = byItem.values.toList()..sort((a, b) => b.qty.compareTo(a.qty));
    return l;
  }

  static String _num(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

  Future<void> _export(BuildContext context, bool pdf) async {
    final lines = _lines();
    final rows = <List<String>>[
      for (final l in lines)
        [
          l.name,
          tradeLabel(l.trade),
          l.unit,
          '${l.qty}',
          l.price == null ? '—' : _num(l.price!),
          l.cost == null ? '—' : _num(l.cost!),
        ],
    ];
    final total = lines.fold<double>(0, (s, l) => s + (l.cost ?? 0));
    if (lines.any((l) => l.cost != null)) {
      rows.add(['الإجمالي', '', '', '${lines.fold<int>(0, (s, l) => s + l.qty)}', '', _num(total)]);
    }
    final t = ExportTable(
        'مشروع ${project.name}',
        ['الصنف', 'المهنة', 'الوحدة', 'الكمية المسحوبة', 'سعر الوحدة', 'التكلفة'],
        rows);
    try {
      final name =
          'project_${project.name}_${DateTime.now().millisecondsSinceEpoch}';
      if (pdf) {
        await ExportService.savePdf(name, '$kAppName - تقرير مشروع', [t]);
      } else {
        await ExportService.saveExcel(name, [t]);
      }
      if (context.mounted) showMsg(context, 'تم التصدير.');
    } catch (e) {
      if (context.mounted) showMsg(context, 'فشل التصدير: $e', error: true);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final lines = _lines();
    final outs = _outs;
    final total = lines.fold<double>(0, (s, l) => s + (l.cost ?? 0));
    final anyCost = lines.any((l) => l.cost != null);

    return PageBody(
      maxWidth: 800,
      child: ListView(padding: const EdgeInsets.all(16), children: [
        SectionCard(
          title: project.name,
          trailing: Chip(
            label: Text(project.isActive ? 'شغال' : 'خلص'),
            backgroundColor:
                project.isActive ? cs.primaryContainer : cs.surfaceContainerHighest,
            side: BorderSide.none,
            visualDensity: VisualDensity.compact,
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (project.client.isNotEmpty) Text('العميل: ${project.client}'),
            if (project.location.isNotEmpty) Text('الموقع: ${project.location}'),
            if (project.createdAt != null)
              Text('بدأ: ${fmtDate(project.createdAt!)}'),
            const SizedBox(height: 8),
            Text('عدد حركات السحب: ${outs.length}'),
          ]),
        ),
        SectionCard(
          title: 'الأصناف المسحوبة (${lines.length})',
          trailing: Wrap(spacing: 4, children: [
            IconButton(
                tooltip: 'Excel',
                onPressed: lines.isEmpty ? null : () => _export(context, false),
                icon: const Icon(Icons.table_chart_outlined)),
            IconButton(
                tooltip: 'PDF',
                onPressed: lines.isEmpty ? null : () => _export(context, true),
                icon: const Icon(Icons.picture_as_pdf_outlined)),
          ]),
          child: lines.isEmpty
              ? const Text('مفيش سحب على المشروع ده لسه.')
              : SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: DataTable(columns: const [
                    DataColumn(label: Text('الصنف')),
                    DataColumn(label: Text('الكمية')),
                    DataColumn(label: Text('سعر الوحدة')),
                    DataColumn(label: Text('التكلفة')),
                  ], rows: [
                    for (final l in lines)
                      DataRow(cells: [
                        DataCell(Text('${l.name} (${l.unit})')),
                        DataCell(Text('${l.qty}')),
                        DataCell(Text(l.price == null ? '—' : _num(l.price!))),
                        DataCell(Text(l.cost == null ? '—' : _num(l.cost!))),
                      ]),
                    if (anyCost)
                      DataRow(cells: [
                        const DataCell(Text('الإجمالي',
                            style: TextStyle(fontWeight: FontWeight.w700))),
                        DataCell(Text('${lines.fold<int>(0, (s, l) => s + l.qty)}',
                            style: const TextStyle(fontWeight: FontWeight.w700))),
                        const DataCell(Text('')),
                        DataCell(Text(_num(total),
                            style: const TextStyle(fontWeight: FontWeight.w700))),
                      ]),
                  ]),
                ),
        ),
        SectionCard(
          title: 'آخر الحركات على المشروع',
          child: outs.isEmpty
              ? const Text('مفيش حركات.')
              : Column(children: [
                  for (final m in outs.take(20))
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      leading: Icon(movementIcon(m.type),
                          color: movementColor(m.type)),
                      title: Text('${m.itemName}  •  ${m.qty}'),
                      subtitle: Text(m.byName),
                      trailing: Text(fmtDateTime(m.ts)),
                    ),
                ]),
        ),
      ]),
    );
  }
}
