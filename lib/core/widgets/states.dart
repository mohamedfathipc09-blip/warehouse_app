import 'package:flutter/material.dart';

/// Reusable loading / empty / error states used by every screen.
class LoadingView extends StatelessWidget {
  const LoadingView({super.key});
  @override
  Widget build(BuildContext context) =>
      const Center(child: CircularProgressIndicator());
}

class MessageView extends StatelessWidget {
  const MessageView({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.actionLabel,
    this.onAction,
  });
  final IconData icon;
  final String title;
  final String? message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 56, color: t.colorScheme.outline),
              const SizedBox(height: 12),
              Text(title,
                  textAlign: TextAlign.center, style: t.textTheme.titleLarge),
              if (message != null) ...[
                const SizedBox(height: 8),
                Text(message!, textAlign: TextAlign.center),
              ],
              if (onAction != null) ...[
                const SizedBox(height: 16),
                FilledButton.tonal(
                    onPressed: onAction, child: Text(actionLabel ?? 'حاول تاني')),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Pulsing grey box used to build skeleton loading layouts.
class SkeletonBox extends StatefulWidget {
  const SkeletonBox({super.key, this.width, this.height = 14, this.radius = 8});
  final double? width;
  final double height;
  final double radius;
  @override
  State<SkeletonBox> createState() => _SkeletonBoxState();
}

class _SkeletonBoxState extends State<SkeletonBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 900))
    ..repeat(reverse: true);
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context).colorScheme.surfaceContainerHighest;
    return FadeTransition(
      opacity: Tween(begin: 0.45, end: 1.0).animate(_c),
      child: Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(
            color: base, borderRadius: BorderRadius.circular(widget.radius)),
      ),
    );
  }
}

/// Skeleton that mimics a list of cards while data loads.
class SkeletonList extends StatelessWidget {
  const SkeletonList({super.key, this.count = 6, this.dense = false});
  final int count;
  final bool dense;
  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      itemCount: count,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (c, i) => Card(
        child: Padding(
          padding: EdgeInsets.all(dense ? 10 : 14),
          child: Row(children: [
            SkeletonBox(width: dense ? 36 : 48, height: dense ? 36 : 48, radius: 10),
            const SizedBox(width: 12),
            const Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SkeletonBox(width: 160, height: 14),
                SizedBox(height: 8),
                SkeletonBox(width: 220, height: 11),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Skeleton that mimics the inventory grid while data loads.
class SkeletonGrid extends StatelessWidget {
  const SkeletonGrid({super.key, this.count = 8});
  final int count;
  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 240,
          mainAxisExtent: 250,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12),
      itemCount: count,
      itemBuilder: (c, i) => Card(
        clipBehavior: Clip.antiAlias,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const SkeletonBox(height: 110, radius: 0),
          Padding(
            padding: const EdgeInsets.all(10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: const [
              SkeletonBox(width: 130, height: 14),
              SizedBox(height: 8),
              SkeletonBox(width: 90, height: 11),
              SizedBox(height: 12),
              SkeletonBox(height: 8),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// Skeleton for pages made of section cards (dashboard / reports / details).
class SkeletonCards extends StatelessWidget {
  const SkeletonCards({super.key, this.count = 3});
  final int count;
  @override
  Widget build(BuildContext context) {
    return ListView(padding: const EdgeInsets.all(16), children: [
      for (var i = 0; i < count; i++)
        Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: const [
              SkeletonBox(width: 140, height: 16),
              SizedBox(height: 14),
              SkeletonBox(height: 12),
              SizedBox(height: 8),
              SkeletonBox(height: 12),
              SizedBox(height: 8),
              SkeletonBox(width: 200, height: 12),
            ]),
          ),
        ),
    ]);
  }
}

class ErrorView extends StatelessWidget {
  const ErrorView({super.key, required this.error, this.onRetry});
  final Object error;
  final VoidCallback? onRetry;
  @override
  Widget build(BuildContext context) => MessageView(
        icon: Icons.error_outline,
        title: 'حصلت مشكلة',
        message: error.toString(),
        actionLabel: 'حاول تاني',
        onAction: onRetry,
      );
}
