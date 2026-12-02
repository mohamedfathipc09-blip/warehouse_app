import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/inventory/domain/models.dart';
import '../theme/app_theme.dart';
import 'states.dart';

const kColorOk = AppColors.ok;
const kColorLow = AppColors.low;
const kColorOut = AppColors.out;

Color statusColor(StockStatus s) => switch (s) {
      StockStatus.ok => kColorOk,
      StockStatus.low => kColorLow,
      StockStatus.out => kColorOut,
    };

String statusLabel(StockStatus s) => switch (s) {
      StockStatus.ok => 'متاح',
      StockStatus.low => 'قرب ينفد',
      StockStatus.out => 'نفد',
    };

/// Calm per-trade icon used in placeholders and chips.
IconData tradeIcon(String trade) => switch (trade) {
      'electrical' => Icons.electric_bolt_outlined,
      'plumbing' => Icons.water_drop_outlined,
      'carpentry' => Icons.carpenter_outlined,
      'painting' => Icons.format_paint_outlined,
      'hvac' => Icons.ac_unit_outlined,
      'welding' => Icons.construction_outlined,
      'tiling' => Icons.grid_view_outlined,
      _ => Icons.inventory_2_outlined,
    };

/// Muted per-trade color for chips (readable on light and dark cards).
Color tradeColor(String trade) => switch (trade) {
      'electrical' => const Color(0xFFB07C2A),
      'plumbing' => const Color(0xFF2F6FB5),
      'carpentry' => const Color(0xFF8D6E63),
      'painting' => const Color(0xFF7E57C2),
      'hvac' => const Color(0xFF4A90A4),
      'welding' => const Color(0xFFB0552F),
      'tiling' => const Color(0xFF5E8C61),
      _ => const Color(0xFF6B7280),
    };

Color movementColor(MovementType t) => switch (t) {
      MovementType.inn => kColorOk,
      MovementType.out => kColorOut,
      MovementType.adjust => AppColors.info,
    };

IconData movementIcon(MovementType t) => switch (t) {
      MovementType.inn => Icons.add_circle_outline,
      MovementType.out => Icons.remove_circle_outline,
      MovementType.adjust => Icons.tune,
    };

/// Builds loading / error / data states for an [AsyncValue].
Widget asyncBody<T>(AsyncValue<T> v, Widget Function(T data) builder,
    {VoidCallback? onRetry, Widget? loading}) {
  return v.when(
    loading: () => loading ?? const LoadingView(),
    error: (e, _) => ErrorView(error: e, onRetry: onRetry),
    data: builder,
  );
}

/// Small colored chip showing the stock status.
class StatusChip extends StatelessWidget {
  const StatusChip(this.status, {super.key});
  final StockStatus status;
  @override
  Widget build(BuildContext context) {
    final c = statusColor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
          color: c.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(20)),
      child: Text(statusLabel(status),
          style: TextStyle(color: c, fontSize: 12, fontWeight: FontWeight.w700)),
    );
  }
}

/// Bar showing current stock against the alert threshold, with a small
/// tick marking where the minimum sits on the scale.
/// Full bar = twice the minimum (or the qty when there is no minimum).
class StockBar extends StatelessWidget {
  const StockBar(this.item, {super.key});
  final Item item;
  @override
  Widget build(BuildContext context) {
    final cap = item.minQty > 0 ? item.minQty * 2 : (item.qty > 0 ? item.qty : 1);
    final v = (item.qty / cap).clamp(0.0, 1.0);
    final minFrac = item.minQty > 0 ? (item.minQty / cap).clamp(0.0, 1.0) : null;
    final bar = ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: LinearProgressIndicator(
        value: v,
        minHeight: 8,
        color: statusColor(item.status),
        backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
      ),
    );
    if (minFrac == null) return bar;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final tickColor = Theme.of(context).colorScheme.onSurfaceVariant;
    return LayoutBuilder(
      builder: (c, b) {
        final x = minFrac * b.maxWidth;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: bar,
            ),
            Positioned(
              left: rtl ? null : x - 1,
              right: rtl ? x - 1 : null,
              top: 0,
              child: Container(width: 2, height: 14, color: tickColor),
            ),
          ],
        );
      },
    );
  }
}

/// Item picture from the stored base64 thumbnail (or a placeholder).
class ItemThumb extends StatelessWidget {
  const ItemThumb(this.base64Data,
      {super.key, this.size = 56, this.radius = 12, this.trade});
  final String? base64Data;
  final double size;
  final double radius;

  /// When set, the no-photo placeholder shows the trade icon instead of a
  /// generic box (calm grey + trade icon).
  final String? trade;
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    Widget child;
    if (base64Data != null && base64Data!.isNotEmpty) {
      child = Image.memory(base64Decode(base64Data!),
          width: size, height: size, fit: BoxFit.cover, gaplessPlayback: true);
    } else {
      child = Container(
        width: size,
        height: size,
        color: t.colorScheme.surfaceContainerHighest,
        child: Icon(trade == null ? Icons.inventory_2_outlined : tradeIcon(trade!),
            size: size * 0.45, color: t.colorScheme.outline),
      );
    }
    return ClipRRect(borderRadius: BorderRadius.circular(radius), child: child);
  }
}

Future<bool> confirm(BuildContext context,
    {required String title, required String message, String action = 'تأكيد', bool danger = false}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
        FilledButton(
          style: FilledButton.styleFrom(
              minimumSize: const Size(96, 44),
              backgroundColor: danger ? kColorOut : null),
          onPressed: () => Navigator.pop(c, true),
          child: Text(action),
        ),
      ],
    ),
  );
  return ok == true;
}

void showMsg(BuildContext context, String text, {bool error = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(text),
      backgroundColor: error ? kColorOut : null,
    ));
}

/// Centers content and limits its width on big screens.
class PageBody extends StatelessWidget {
  const PageBody({super.key, required this.child, this.maxWidth = 1100});
  final Widget child;
  final double maxWidth;
  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth), child: child),
      );
}

class SectionCard extends StatelessWidget {
  const SectionCard({super.key, required this.title, required this.child, this.trailing});
  final String title;
  final Widget child;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) => Card(
        margin: const EdgeInsets.only(bottom: 12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                  child: Text(title,
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700))),
              ?trailing,
            ]),
            const SizedBox(height: 12),
            child,
          ]),
        ),
      );
}
