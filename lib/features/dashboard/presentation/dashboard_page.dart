import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/format.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/states.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../inventory/domain/models.dart';
import '../../inventory/presentation/inventory_providers.dart';

/// Totals of withdrawn quantity per key (item / tech / project...).
List<MapEntry<String, int>> sumOut(Iterable<Movement> ms, String Function(Movement) key) {
  final m = <String, int>{};
  for (final x in ms) {
    if (x.type != MovementType.out) continue;
    m.update(key(x), (v) => v + x.qty, ifAbsent: () => x.qty);
  }
  final l = m.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
  return l;
}

class DashboardPage extends ConsumerStatefulWidget {
  const DashboardPage({super.key});
  @override
  ConsumerState<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends ConsumerState<DashboardPage> {
  int _days = 30;

  @override
  Widget build(BuildContext context) {
    final items = ref.watch(itemsProvider);
    final moves = ref.watch(movementsProvider);
    return asyncBody(items, (its) {
      return asyncBody(moves, (ms) => _content(context, its, ms),
          onRetry: () => ref.invalidate(movementsProvider),
          loading: const SkeletonCards(count: 3));
    },
        onRetry: () => ref.invalidate(itemsProvider),
        loading: const SkeletonCards(count: 3));
  }

  Widget _content(BuildContext context, List<Item> items, List<Movement> ms) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final low = items.where((i) => i.status == StockStatus.low).length;
    final out = items.where((i) => i.status == StockStatus.out).length;
    final todayCount = ms.where((m) => !m.ts.isBefore(today)).length;
    final alerts = items.where((i) => i.status != StockStatus.ok).toList()
      ..sort((a, b) {
        if (a.status != b.status) return a.status == StockStatus.out ? -1 : 1;
        return a.qty.compareTo(b.qty);
      });
    final since = now.subtract(Duration(days: _days));
    final top = sumOut(ms.where((m) => m.ts.isAfter(since)), (m) => m.itemName)
        .take(10)
        .toList();
    final user = ref.watch(currentUserProvider).value!;

    return PageBody(
      child: ListView(padding: const EdgeInsets.all(16), children: [
        LayoutBuilder(builder: (c, box) {
          final cols = box.maxWidth >= 700 ? 4 : 2;
          final w = (box.maxWidth - 12 * (cols - 1)) / cols;
          Widget card(String t, int v, IconData i, Color col) => SizedBox(
                width: w,
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(children: [
                      CircleAvatar(
                          backgroundColor: col.withValues(alpha: 0.15),
                          child: Icon(i, color: col)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('$v',
                                  style: Theme.of(context)
                                      .textTheme
                                      .headlineSmall
                                      ?.copyWith(fontWeight: FontWeight.w800)),
                              Text(t, style: Theme.of(context).textTheme.bodySmall),
                            ]),
                      ),
                    ]),
                  ),
                ),
              );
          return Wrap(spacing: 12, runSpacing: 12, children: [
            card('إجمالي الأصناف', items.length, Icons.inventory_2_outlined,
                Theme.of(context).colorScheme.primary),
            card('قرب ينفد', low, Icons.warning_amber_rounded, kColorLow),
            card('نفد', out, Icons.remove_shopping_cart_outlined, kColorOut),
            card('حركات النهارده', todayCount, Icons.swap_vert, AppColors.info),
          ]);
        }),
        const SizedBox(height: 12),
        SectionCard(
          title: 'التنبيهات (${alerts.length})',
          child: alerts.isEmpty
              ? const Text('كل الأصناف فوق الحد الأدنى.')
              : Column(children: [
                  for (final i in alerts.take(8))
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: ItemThumb(i.thumb, size: 40, radius: 8),
                      title: Text(i.name),
                      subtitle: Text(
                          '${tradeLabel(i.trade)}  •  المتاح ${i.qty} ${i.unit}  •  الحد الأدنى ${i.minQty}'),
                      trailing: StatusChip(i.status),
                      onTap: () => context.go('/inventory/${i.id}'),
                    ),
                ]),
        ),
        SectionCard(
          title: 'أكتر 10 أصناف سحبًا',
          trailing: SegmentedButton<int>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: 7, label: Text('7 أيام')),
              ButtonSegment(value: 30, label: Text('30 يوم')),
              ButtonSegment(value: 90, label: Text('90 يوم')),
            ],
            selected: {_days},
            onSelectionChanged: (s) => setState(() => _days = s.first),
          ),
          child: top.isEmpty
              ? const Text('مفيش سحب في الفترة دي.')
              : Column(children: [
                  for (final e in top) _BarRow(e.key, e.value, top.first.value),
                ]),
        ),
        SectionCard(title: 'السحب الشهري (آخر 6 شهور)', child: _MonthlyChart(ms)),
        SectionCard(
          title: user.isAdmin ? 'آخر الحركات' : 'آخر حركات تخصصك',
          child: ms.isEmpty
              ? const Text('مفيش حركات لسه.')
              : Column(children: [
                  for (final m in ms.take(8)) MovementTile(m, dense: true),
                ]),
        ),
      ]),
    );
  }
}

class _BarRow extends StatelessWidget {
  const _BarRow(this.label, this.value, this.max);
  final String label;
  final int value;
  final int max;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme.primary;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(children: [
        SizedBox(width: 120, child: Text(label, overflow: TextOverflow.ellipsis)),
        Expanded(
          child: Stack(children: [
            Container(
                height: 18,
                decoration: BoxDecoration(
                    color: c.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(6))),
            FractionallySizedBox(
              widthFactor: max == 0 ? 0 : value / max,
              child: Container(
                  height: 18,
                  decoration: BoxDecoration(
                      color: c, borderRadius: BorderRadius.circular(6))),
            ),
          ]),
        ),
        SizedBox(width: 48, child: Text('$value', textAlign: TextAlign.end)),
      ]),
    );
  }
}

class _MonthlyChart extends StatelessWidget {
  const _MonthlyChart(this.ms);
  final List<Movement> ms;
  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final months = [
      for (var i = 5; i >= 0; i--) DateTime(now.year, now.month - i, 1)
    ];
    final totals = [
      for (final m in months)
        ms
            .where((x) =>
                x.type == MovementType.out &&
                x.ts.year == m.year &&
                x.ts.month == m.month)
            .fold<int>(0, (a, b) => a + b.qty)
    ];
    final maxV = totals.fold<int>(0, (a, b) => a > b ? a : b);
    final primary = Theme.of(context).colorScheme.primary;
    return SizedBox(
      height: 200,
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: BarChart(BarChartData(
          maxY: maxV == 0 ? 10 : maxV * 1.2,
          gridData: const FlGridData(drawVerticalLine: false),
          borderData: FlBorderData(show: false),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(),
            rightTitles: const AxisTitles(),
            leftTitles: const AxisTitles(
                sideTitles: SideTitles(showTitles: true, reservedSize: 36)),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                getTitlesWidget: (v, _) {
                  final m = months[v.toInt()];
                  return Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text('${m.month}/${m.year % 100}',
                        style: const TextStyle(fontSize: 11)),
                  );
                },
              ),
            ),
          ),
          barGroups: [
            for (var i = 0; i < totals.length; i++)
              BarChartGroupData(x: i, barRods: [
                BarChartRodData(
                    toY: totals[i].toDouble(),
                    color: primary,
                    width: 22,
                    borderRadius: BorderRadius.circular(4)),
              ]),
          ],
        )),
      ),
    );
  }
}

/// One ledger row, used on the dashboard, item page and movements log.
class MovementTile extends StatelessWidget {
  const MovementTile(this.m, {super.key, this.dense = false});
  final Movement m;
  final bool dense;
  @override
  Widget build(BuildContext context) {
    final c = movementColor(m.type);
    final sign = m.type == MovementType.inn
        ? '+'
        : m.type == MovementType.out
            ? '-'
            : (m.after >= m.before ? '+' : '-');
    final sub = [
      m.byName,
      if (m.project.isNotEmpty) m.project,
      fmtDateTime(m.ts),
    ].join('  •  ');
    return ListTile(
      dense: dense,
      contentPadding: EdgeInsets.zero,
      leading: CircleAvatar(
          radius: dense ? 16 : 20,
          backgroundColor: c.withValues(alpha: 0.15),
          child: Icon(movementIcon(m.type), color: c, size: dense ? 18 : 22)),
      title: Text('${m.type.label}  ${m.itemName}'),
      subtitle: Text(m.note.isEmpty ? sub : '$sub\n${m.note}'),
      isThreeLine: m.note.isNotEmpty,
      trailing: Text('$sign${m.qty}',
          style: TextStyle(color: c, fontWeight: FontWeight.w800, fontSize: 16)),
    );
  }
}
