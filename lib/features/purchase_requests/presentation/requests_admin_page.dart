import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../../../core/utils/format.dart';
import '../../../core/widgets/states.dart';
import '../data/purchase_request_repository.dart';
import '../domain/purchase_request.dart';
import 'my_requests_page.dart';
import 'request_widgets.dart';

final _allProvider = StreamProvider<List<PurchaseRequest>>((ref) {
  return ref.watch(purchaseRequestRepositoryProvider).watchAll();
});

final _filterProvider = StateProvider<String>((ref) => 'open');

/// Admin/storekeeper: every purchase request with status filters and the
/// management actions (inside the shared details sheet).
class RequestsAdminPage extends ConsumerWidget {
  const RequestsAdminPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(_allProvider);
    final filter = ref.watch(_filterProvider);
    return Scaffold(
      body: list.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(error: '$e'),
        data: (reqs) {
          final open = reqs.where((r) => r.isOpen).toList();
          final shown = switch (filter) {
            'open' => open,
            'all' => reqs,
            _ => reqs.where((r) => r.status == filter).toList(),
          };
          final counts = {for (final s in RequestStatus.all) s: reqs.where((r) => r.status == s).length};
          return Column(children: [
            SizedBox(
              height: 52,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                children: [
                  _chip(ref, 'open', 'الحالية (${open.length})', filter),
                  _chip(ref, 'all', 'الكل (${reqs.length})', filter),
                  for (final s in RequestStatus.all)
                    if ((counts[s] ?? 0) > 0)
                      _chip(ref, s, '${RequestStatus.label(s)} (${counts[s]})', filter),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: shown.isEmpty
                  ? const Center(child: Text('مفيش طلبات هنا.'))
                  : ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: shown.length,
                      itemBuilder: (c, i) => _AdminTile(req: shown[i]),
                    ),
            ),
          ]);
        },
      ),
    );
  }

  Widget _chip(WidgetRef ref, String value, String label, String current) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 8),
      child: FilterChip(
        label: Text(label),
        selected: current == value,
        onSelected: (_) => ref.read(_filterProvider.notifier).state = value,
      ),
    );
  }
}

class _AdminTile extends StatelessWidget {
  const _AdminTile({required this.req});
  final PurchaseRequest req;

  @override
  Widget build(BuildContext context) {
    final names = req.items.map((i) => i.name).take(2).join('، ');
    final more = req.items.length > 2 ? ' +${req.items.length - 2}' : '';
    return Card(
      child: ListTile(
        onTap: () => showRequestDetails(context, req),
        title: Row(children: [
          Expanded(
            child: Text('${req.requestNumber}  •  ${req.byName}',
                overflow: TextOverflow.ellipsis),
          ),
          const SizedBox(width: 6),
          PriorityChip(req.priority),
          const SizedBox(width: 6),
          RequestStatusChip(req.status),
        ]),
        subtitle: Text(
          '$names$more'
          '${req.createdAt == null ? '' : '  •  ${fmtDateTime(req.createdAt!)}'}',
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }
}
