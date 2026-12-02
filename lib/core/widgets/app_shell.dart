import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/presentation/auth_providers.dart';
import '../../features/notifications/data/notification_repository.dart';
import '../constants.dart';
import '../connectivity.dart';
import '../theme/theme_mode_provider.dart';
import 'common.dart';

class _Dest {
  const _Dest(this.path, this.label, this.icon,
      {this.adminOnly = false, this.techOnly = false});
  final String path;
  final String label;
  final IconData icon;
  final bool adminOnly;
  final bool techOnly;
}

const _dests = [
  _Dest('/home', 'الرئيسية', Icons.dashboard_outlined),
  _Dest('/inventory', 'المخزون', Icons.inventory_2_outlined),
  _Dest('/movements', 'الحركات', Icons.swap_vert),
  _Dest('/quickout', 'سحب سريع', Icons.shopping_cart_outlined),
  _Dest('/custody', 'العهدة', Icons.handyman_outlined, adminOnly: true),
  _Dest('/mycustody', 'عهدتي', Icons.back_hand_outlined, techOnly: true),
  _Dest('/myrequests', 'طلباتي', Icons.shopping_basket_outlined, techOnly: true),
  _Dest('/purchases', 'المشتريات', Icons.shopping_bag_outlined, adminOnly: true),
  _Dest('/requests', 'طلبات الشراء', Icons.playlist_add_check_outlined,
      adminOnly: true),
  _Dest('/stocktake', 'الجرد', Icons.fact_check_outlined, adminOnly: true),
  _Dest('/approvals', 'موافقات السحب', Icons.approval_outlined,
      adminOnly: true),
  _Dest('/audit', 'سجل التدقيق', Icons.history, adminOnly: true),
  _Dest('/projects', 'المشاريع', Icons.apartment, adminOnly: true),
  _Dest('/reports', 'التقارير', Icons.bar_chart, adminOnly: true),
  _Dest('/accounts', 'الحسابات', Icons.group_outlined, adminOnly: true),
];

/// App frame: side rail on wide screens, compact bottom bar + more sheet on phones.
class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.location, required this.child});
  final String location;
  final Widget child;

  void _openMoreSheet(
    BuildContext context,
    List<_Dest> overflowDests,
    String currentLocation,
  ) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) {
        final cs = Theme.of(sheetContext).colorScheme;
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.72,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                  child: Text(
                    'باقي الأقسام',
                    style: Theme.of(sheetContext)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                const Divider(height: 1),
                Flexible(
                  child: GridView.builder(
                    padding: const EdgeInsets.all(12),
                    shrinkWrap: true,
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      mainAxisSpacing: 10,
                      crossAxisSpacing: 10,
                      childAspectRatio: 1.05,
                    ),
                    itemCount: overflowDests.length,
                    itemBuilder: (_, i) {
                      final d = overflowDests[i];
                      final selected = currentLocation.startsWith(d.path);
                      return InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () {
                          Navigator.of(sheetContext).pop();
                          context.go(d.path);
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 8),
                          decoration: BoxDecoration(
                            color: selected
                                ? cs.secondaryContainer
                                : cs.surfaceContainerHighest.withAlpha(90),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                d.icon,
                                size: 24,
                                color: selected
                                    ? cs.onSecondaryContainer
                                    : cs.onSurfaceVariant,
                              ),
                              const SizedBox(height: 6),
                              Text(
                                d.label,
                                textAlign: TextAlign.center,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: selected
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: selected
                                      ? cs.onSecondaryContainer
                                      : cs.onSurface,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider).value;
    if (user == null) return const SizedBox.shrink();
    final mode = ref.watch(themeModeProvider);
    final offline = ref.watch(offlineProvider).value ?? false;
    final dests = _dests.where((d) {
      if (d.adminOnly) {
        return user.isAdmin ||
            (user.isStorekeeper &&
                (d.path == '/reports' || d.path == '/requests'));
      }
      if (d.techOnly) return !user.isAdmin && !user.isStorekeeper;
      return true;
    }).toList();

    var index = dests.indexWhere((d) => location.startsWith(d.path));
    if (index < 0) index = 0;
    final wide = MediaQuery.sizeOf(context).width >= 800;

    const maxPrimaryTabs = 4;
    final hasOverflow = dests.length > maxPrimaryTabs;
    final primaryDests =
        hasOverflow ? dests.take(maxPrimaryTabs).toList() : dests;
    final overflowDests =
        hasOverflow ? dests.skip(maxPrimaryTabs).toList() : const <_Dest>[];

    final moreSelected = hasOverflow && index >= maxPrimaryTabs;
    final navSelectedIndex = moreSelected
        ? primaryDests.length
        : (index < primaryDests.length ? index : 0);

    final appBarFg =
        Theme.of(context).appBarTheme.foregroundColor ?? Colors.white;

    final actions = [
      Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Text(
            '${user.name}  •  ${user.isAdmin ? 'مدير' : user.isStorekeeper ? 'أمين مخزن' : 'فني'}',
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: appBarFg),
          ),
        ),
      ),
      IconButton(
        tooltip: 'الإشعارات',
        icon: Badge(
          isLabelVisible: ref.watch(unreadCountProvider) > 0,
          label: Text('${ref.watch(unreadCountProvider)}'),
          child: const Icon(Icons.notifications_outlined),
        ),
        onPressed: () => context.push('/notifications'),
      ),
      IconButton(
        tooltip: 'الوضع الداكن',
        icon: Icon(mode == ThemeMode.dark
            ? Icons.light_mode_outlined
            : Icons.dark_mode_outlined),
        onPressed: () => ref.read(themeModeProvider.notifier).toggle(),
      ),
      IconButton(
        tooltip: 'تسجيل الخروج',
        icon: const Icon(Icons.logout),
        onPressed: () async {
          final ok = await confirm(context,
              title: 'تسجيل الخروج',
              message: 'متأكد إنك عايز تخرج؟',
              action: 'خروج');
          if (ok) await ref.read(authRepositoryProvider).signOut();
        },
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Row(mainAxisSize: MainAxisSize.min, children: [
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                borderRadius: BorderRadius.circular(8)),
            child: Image.asset('assets/images/logo.png', height: 42),
          ),
          const SizedBox(width: 10),
          const Flexible(
              child: Text(kAppName, overflow: TextOverflow.ellipsis)),
        ]),
        actions: wide ? actions : actions.sublist(1),
        bottom: offline
            ? const PreferredSize(
                preferredSize: Size.fromHeight(30), child: _OfflineNote())
            : null,
      ),
      body: wide
          ? Row(children: [
              _SideRail(
                dests: dests,
                selectedIndex: index,
                onSelected: (i) => context.go(dests[i].path),
              ),
              const VerticalDivider(width: 1),
              Expanded(child: child),
            ])
          : child,
      bottomNavigationBar: wide
          ? null
          : NavigationBar(
              selectedIndex: navSelectedIndex,
              labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
              onDestinationSelected: (i) {
                if (hasOverflow && i == primaryDests.length) {
                  _openMoreSheet(context, overflowDests, location);
                  return;
                }
                context.go(primaryDests[i].path);
              },
              destinations: [
                for (final d in primaryDests)
                  NavigationDestination(icon: Icon(d.icon), label: d.label),
                if (hasOverflow)
                  NavigationDestination(
                    icon: Icon(moreSelected ? Icons.menu_open : Icons.more_horiz),
                    label: 'المزيد',
                  ),
              ],
            ),
    );
  }
}

class _SideRail extends StatelessWidget {
  const _SideRail({
    required this.dests,
    required this.selectedIndex,
    required this.onSelected,
  });

  final List<_Dest> dests;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: cs.surface,
      child: SizedBox(
        width: 96,
        child: ListView.builder(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
          itemCount: dests.length,
          itemBuilder: (context, i) {
            final d = dests[i];
            final selected = i == selectedIndex;
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => onSelected(i),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        width: 56,
                        height: 32,
                        decoration: BoxDecoration(
                          color: selected
                              ? cs.secondaryContainer
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Icon(
                          d.icon,
                          size: 22,
                          color: selected
                              ? cs.onSecondaryContainer
                              : cs.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        d.label,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight:
                              selected ? FontWeight.w700 : FontWeight.w500,
                          color: selected ? cs.onSurface : cs.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _OfflineNote extends StatelessWidget {
  const _OfflineNote();

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        color: Colors.orange.shade100,
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: const Text(
            'مفيش اتصال بالإنترنت - تعديلاتك هتتسجل أول ما النت يرجع',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.black87, fontSize: 13)),
      );
}