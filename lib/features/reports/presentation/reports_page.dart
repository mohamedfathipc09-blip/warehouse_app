import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants.dart';
import '../../../core/export/export_service.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/states.dart';
import '../../dashboard/presentation/dashboard_page.dart';
import '../../inventory/domain/models.dart';
import '../../inventory/presentation/inventory_providers.dart';

/// Admin reports: most used, stagnant, per technician, per project.
class ReportsPage extends ConsumerStatefulWidget {
  const ReportsPage({super.key});
  @override
  ConsumerState<ReportsPage> createState() => _ReportsPageState();
}

class _Stagnant {
  _Stagnant(this.item, this.lastOut);
  final Item item;
  final DateTime? lastOut;
}

class _ReportsPageState extends ConsumerState<ReportsPage> {
  int _days = 30;
  int _stagnantDays = 60;

  List<_Stagnant> _stagnant(List<Item> items, List<Movement> ms) {
    final last = <String, DateTime>{};
    for (final m in ms) {
      if (m.type != MovementType.out) continue;
      final cur = last[m.itemId];
      if (cur == null || m.ts.isAfter(cur)) last[m.itemId] = m.ts;
    }
    final cutoff = DateTime.now().subtract(Duration(days: _stagnantDays));
    final l = items
        .where((i) => i.qty > 0)
        .map((i) => _Stagnant(i, last[i.id]))
        .where((s) => s.lastOut == null || s.lastOut!.isBefore(cutoff))
        .toList()
      ..sort((a, b) => (a.lastOut ?? DateTime(2000)).compareTo(b.lastOut ?? DateTime(2000)));
    return l;
  }

  List<ExportTable> _tables(List<Item> items, List<Movement> ms) {
    final period = ms.where((m) => m.ts.isAfter(DateTime.now().subtract(Duration(days: _days)))).toList();
    List<List<String>> rows(List<MapEntry<String, int>> e) => [for (final x in e) [x.key, '${x.value}']];
    final perItem = sumOut(period, (m) => m.itemName);
    final perTech = sumOut(period, (m) => m.byName);
    final perProject = sumOut(period, (m) => m.project.trim().isEmpty ? '(بدون مشروع)' : m.project.trim());
    return [
      ExportTable('الأكثر استخدامًا', ['الصنف', 'الكمية المسحوبة'], rows(perItem.take(10).toList())),
      ExportTable('الراكد', ['الصنف', 'المهنة', 'الكمية', 'آخر سحب'], [
        for (final s in _stagnant(items, ms))
          [s.item.name, tradeLabel(s.item.trade), '${s.item.qty}', s.lastOut == null ? 'مفيش' : fmtDate(s.lastOut!)]
      ]),
      ExportTable('استهلاك الفنيين', ['الفني', 'الكمية المسحوبة'], rows(perTech)),
      ExportTable('استهلاك المشاريع', ['المشروع', 'الكمية المسحوبة'], rows(perProject)),
    ];
  }

  Future<void> _export(List<ExportTable> t, bool pdf) async {
    try {
      final name = 'report_${DateTime.now().millisecondsSinceEpoch}';
      if (pdf) {
        await ExportService.savePdf(name, '$kAppName - تقرير آخر $_days يوم', t);
      } else {
        await ExportService.saveExcel(name, t);
      }
      if (mounted) showMsg(context, 'تم التصدير.');
    } catch (e) {
      if (mounted) showMsg(context, 'فشل التصدير: $e', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = ref.watch(itemsProvider);
    final moves = ref.watch(movementsProvider);
    return asyncBody(items, (its) => asyncBody(moves, (ms) {
          final period = ms.where((m) => m.ts.isAfter(DateTime.now().subtract(Duration(days: _days)))).toList();
          final perItem = sumOut(period, (m) => m.itemName).take(10).toList();
          final perTech = sumOut(period, (m) => m.byName);
          final perProject = sumOut(period, (m) => m.project.trim().isEmpty ? '(بدون مشروع)' : m.project.trim());
          final stagnant = _stagnant(its, ms);
          final tables = _tables(its, ms);

          Widget bars(List<MapEntry<String, int>> e, String empty) => e.isEmpty
              ? Text(empty)
              : Column(children: [for (final x in e) _ReportBar(x.key, x.value, e.first.value)]);

          return PageBody(
            maxWidth: 900,
            child: ListView(padding: const EdgeInsets.all(16), children: [
              Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                SegmentedButton<int>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: 7, label: Text('7 أيام')),
                    ButtonSegment(value: 30, label: Text('30 يوم')),
                    ButtonSegment(value: 90, label: Text('90 يوم')),
                    ButtonSegment(value: 365, label: Text('سنة')),
                  ],
                  selected: {_days},
                  onSelectionChanged: (s) => setState(() => _days = s.first),
                ),
                FilledButton.tonalIcon(
                    style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
                    onPressed: () => _export(tables, false),
                    icon: const Icon(Icons.table_chart_outlined),
                    label: const Text('Excel')),
                FilledButton.tonalIcon(
                    style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
                    onPressed: () => _export(tables, true),
                    icon: const Icon(Icons.picture_as_pdf_outlined),
                    label: const Text('PDF')),
              ]),
              const SizedBox(height: 12),
              SectionCard(title: 'الأكثر استخدامًا', child: bars(perItem, 'مفيش سحب في الفترة دي.')),
              SectionCard(
                title: 'الراكد (${stagnant.length})',
                trailing: DropdownButton<int>(
                  value: _stagnantDays,
                  items: const [
                    DropdownMenuItem(value: 30, child: Text('من 30 يوم')),
                    DropdownMenuItem(value: 60, child: Text('من 60 يوم')),
                    DropdownMenuItem(value: 90, child: Text('من 90 يوم')),
                    DropdownMenuItem(value: 180, child: Text('من 180 يوم')),
                  ],
                  onChanged: (v) => setState(() => _stagnantDays = v ?? 60),
                ),
                child: stagnant.isEmpty
                    ? const Text('كل الأصناف اتسحبت في الفترة دي.')
                    : Column(children: [
                        for (final s in stagnant.take(30))
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            dense: true,
                            leading: ItemThumb(s.item.thumb, size: 36, radius: 8),
                            title: Text(s.item.name),
                            subtitle: Text(
                                '${tradeLabel(s.item.trade)}  •  ${s.item.qty} ${s.item.unit}'),
                            trailing: Text(s.lastOut == null
                                ? 'عمره ما اتسحب'
                                : 'آخر سحب ${fmtDate(s.lastOut!)}'),
                          ),
                      ]),
              ),
              SectionCard(title: 'استهلاك كل فني', child: bars(perTech, 'مفيش سحب في الفترة دي.')),
              SectionCard(title: 'استهلاك كل مشروع', child: bars(perProject, 'مفيش سحب في الفترة دي.')),
            ]),
          );
        }, onRetry: () => ref.invalidate(movementsProvider), loading: const SkeletonCards(count: 3)),
        onRetry: () => ref.invalidate(itemsProvider), loading: const SkeletonCards(count: 3));
  }
}

class _ReportBar extends StatelessWidget {
  const _ReportBar(this.label, this.value, this.max);
  final String label;
  final int value;
  final int max;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme.primary;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(children: [
        SizedBox(width: 130, child: Text(label, overflow: TextOverflow.ellipsis)),
        Expanded(
          child: Stack(children: [
            Container(
                height: 18,
                decoration: BoxDecoration(color: c.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(6))),
            FractionallySizedBox(
              widthFactor: max == 0 ? 0 : value / max,
              child: Container(height: 18, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(6))),
            ),
          ]),
        ),
        SizedBox(width: 48, child: Text('$value', textAlign: TextAlign.end)),
      ]),
    );
  }
}
