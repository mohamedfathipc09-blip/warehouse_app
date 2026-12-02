import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/common.dart';
import '../../../core/widgets/states.dart';
import '../../audit/data/audit_repository.dart';
import '../../auth/presentation/auth_providers.dart';
import '../data/withdrawal_repository.dart';
import '../domain/pending.dart';

final _withdrawalsProvider = StreamProvider<List<PendingWithdrawal>>(
    (ref) => ref.watch(withdrawalRepositoryProvider).watchAll());

/// Admin: over-limit withdrawal requests waiting for approval.
class ApprovalsPage extends ConsumerWidget {
  const ApprovalsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reqs = ref.watch(_withdrawalsProvider);
    return Scaffold(
      body: reqs.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(error: '$e'),
        data: (list) {
          final pending = list.where((r) => r.isPending).toList();
          final done = list.where((r) => !r.isPending).toList();
          return ListView(padding: const EdgeInsets.all(16), children: [
            Text('طلبات سحب مستنية الموافقة (${pending.length})',
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            const Text(
                'الفني لما بيسحب كمية أكبر من حد الصنف، الطلب بيوصل هنا. الموافقة بتنفذ السحب وتسجله في الحركات.'),
            const SizedBox(height: 8),
            if (pending.isEmpty)
              const Card(
                  child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: Text('مفيش طلبات مستنية.')))),
            for (final r in pending)
              _PendingTile(
                  r: r,
                  onApprove: () => _approve(context, ref, r),
                  onReject: () => _reject(context, ref, r)),
            const SizedBox(height: 24),
            Text('طلبات اتقفلت (${done.length})',
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            for (final r in done.take(30)) _PendingTile(r: r),
          ]);
        },
      ),
    );
  }

  Future<void> _approve(
      BuildContext context, WidgetRef ref, PendingWithdrawal r) async {
    final ok = await confirm(context,
        title: 'موافقة على السحب',
        message:
            'هيتسحب ${r.qty} ${r.unit} من ${r.itemName} لمشروع ${r.project}. متأكد؟',
        action: 'موافقة');
    if (!ok) return;
    try {
      final admin = ref.read(currentUserProvider).value!;
      await ref.read(withdrawalRepositoryProvider).approve(admin: admin, req: r);
      unawaited(ref.read(auditRepositoryProvider).log(admin,
          action: 'موافقة على طلب سحب',
          targetType: 'item',
          targetName: r.itemName,
          details: '${r.qty} ${r.unit} لـ ${r.byName} - ${r.project}'));
      if (context.mounted) showMsg(context, 'اتوافق واتنفذ السحب.');
    } catch (e) {
      if (context.mounted) showMsg(context, '$e', error: true);
    }
  }

  Future<void> _reject(
      BuildContext context, WidgetRef ref, PendingWithdrawal r) async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('رفض: ${r.itemName}'),
        content: TextField(
            controller: ctrl,
            decoration:
                const InputDecoration(labelText: 'سبب الرفض (اختياري)')),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('إلغاء')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('رفض الطلب')),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    try {
      final admin = ref.read(currentUserProvider).value!;
      await ref
          .read(withdrawalRepositoryProvider)
          .reject(admin: admin, req: r, note: ctrl.text);
      unawaited(ref.read(auditRepositoryProvider).log(admin,
          action: 'رفض طلب سحب',
          targetType: 'item',
          targetName: r.itemName,
          details: '${r.qty} ${r.unit} لـ ${r.byName}'));
      if (context.mounted) showMsg(context, 'اترفض الطلب.');
    } catch (e) {
      if (context.mounted) showMsg(context, '$e', error: true);
    }
  }
}

class _PendingTile extends StatelessWidget {
  const _PendingTile({required this.r, this.onApprove, this.onReject});
  final PendingWithdrawal r;
  final VoidCallback? onApprove;
  final VoidCallback? onReject;

  @override
  Widget build(BuildContext context) {
    final statusLabel = switch (r.status) {
      'approved' => 'اتوافق عليه',
      'rejected' => 'اترفض',
      _ => 'مستني',
    };
    final statusColor = switch (r.status) {
      'approved' => Colors.green,
      'rejected' => Colors.red,
      _ => Colors.orange,
    };
    final note = r.note.isEmpty ? '' : ' - ${r.note}';
    final decision = r.decisionNote.isEmpty ? '' : ' - سبب الرفض: ${r.decisionNote}';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('${r.itemName} × ${r.qty} ${r.unit}',
              style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 4),
          Text(statusLabel, style: TextStyle(color: statusColor)),
          const SizedBox(height: 4),
          Text('${r.byName} - لمشروع: ${r.project}$note$decision'),
          if (r.isPending) ...[
            const SizedBox(height: 8),
            Wrap(spacing: 8, children: [
              FilledButton.tonal(
                  style: FilledButton.styleFrom(
                      minimumSize: const Size(120, 44)),
                  onPressed: onApprove, child: const Text('موافقة')),
              OutlinedButton(onPressed: onReject, child: const Text('رفض')),
            ]),
          ],
        ]),
      ),
    );
  }
}
