import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/format.dart';
import '../../auth/presentation/auth_providers.dart';
import '../data/notification_repository.dart';

/// In-app notifications: personal + role broadcast, newest first.
class NotificationsPage extends ConsumerWidget {
  const NotificationsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentUserProvider).value;
    final list = ref.watch(myNotificationsProvider);
    if (me == null) return const SizedBox.shrink();

    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: Row(children: [
          Text('الإشعارات', style: Theme.of(context).textTheme.titleLarge),
          const Spacer(),
          TextButton.icon(
            onPressed: () async {
              final all = list.value ?? const [];
              await ref
                  .read(notificationRepositoryProvider)
                  .markAllRead(me.uid, all);
            },
            icon: const Icon(Icons.done_all, size: 18),
            label: const Text('مقروءة كلها'),
          ),
        ]),
      ),
      Expanded(
        child: list.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('$e')),
          data: (items) {
            if (items.isEmpty) {
              return const Center(child: Text('مفيش إشعارات لسه.'));
            }
            return ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: items.length,
              itemBuilder: (c, i) {
                final n = items[i];
                final read = n.isRead(me.uid);
                return Card(
                  margin: const EdgeInsets.symmetric(vertical: 4),
                  child: ListTile(
                    onTap: () async {
                      if (!read) {
                        await ref
                            .read(notificationRepositoryProvider)
                            .markRead(n.id, me.uid);
                      }
                      if (!c.mounted) return;
                      // The reference is a purchase request id; land on the
                      // list that fits the viewer's role.
                      final isMgr = me.isAdmin || me.isStorekeeper;
                      c.go(isMgr ? '/requests' : '/myrequests');
                    },
                    leading: Icon(
                      read
                          ? Icons.notifications_none
                          : Icons.notifications_active_outlined,
                      color: read ? null : Theme.of(c).colorScheme.primary,
                    ),
                    title: Text(n.title,
                        style: TextStyle(
                            fontWeight:
                                read ? FontWeight.normal : FontWeight.w700)),
                    subtitle: Text(n.body),
                    trailing: Text(
                      n.createdAt == null ? '' : fmtDateTime(n.createdAt!),
                      style: Theme.of(c).textTheme.bodySmall,
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    ]);
  }
}
