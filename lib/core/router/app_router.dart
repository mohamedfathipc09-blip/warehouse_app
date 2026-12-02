import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/presentation/auth_providers.dart';
import '../../features/auth/presentation/login_page.dart';
import '../../features/auth/presentation/setup_admin_page.dart';
import '../../features/accounts/presentation/accounts_page.dart';
import '../../features/dashboard/presentation/dashboard_page.dart';
import '../../features/inventory/presentation/inventory_page.dart';
import '../../features/inventory/presentation/item_detail_page.dart';
import '../../features/inventory/presentation/item_form_page.dart';
import '../../features/movements/presentation/movements_page.dart';
import '../../features/projects/presentation/project_report_page.dart';
import '../../features/projects/presentation/projects_page.dart';
import '../../features/custody/presentation/custody_page.dart';
import '../../features/custody/presentation/my_custody_page.dart';
import '../../features/quickout/presentation/quickout_page.dart';
import '../../features/quickout/presentation/scan_page.dart';
import '../../features/reports/presentation/reports_page.dart';
import '../../features/audit/presentation/audit_page.dart';
import '../../features/notifications/presentation/notifications_page.dart';
import '../../features/withdrawals/presentation/approvals_page.dart';
import '../../features/purchases/presentation/purchases_page.dart';
import '../../features/purchase_requests/domain/purchase_request.dart';
import '../../features/purchase_requests/presentation/my_requests_page.dart';
import '../../features/purchase_requests/presentation/new_request_page.dart';
import '../../features/purchase_requests/presentation/requests_admin_page.dart';
import '../../features/stocktake/presentation/stocktake_page.dart';
import '../widgets/app_shell.dart';
import '../widgets/states.dart';

class Routes {
  static const splash = '/';
  static const login = '/login';
  static const setup = '/setup';
  static const home = '/home';
}

/// Bridges Riverpod state changes to go_router's redirect re-evaluation.
class _RouterRefresh extends ChangeNotifier {
  _RouterRefresh(Ref ref) {
    ref.listen(currentUserProvider, (_, _) => notifyListeners());
    ref.listen(needsSetupProvider, (_, _) => notifyListeners());
  }
}

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = _RouterRefresh(ref);
  ref.onDispose(refresh.dispose);

  return GoRouter(
    initialLocation: Routes.splash,
    refreshListenable: refresh,
    redirect: (context, state) {
      final user = ref.read(currentUserProvider);
      final setup = ref.read(needsSetupProvider);
      final loc = state.matchedLocation;

      if (user.isLoading || user.hasError) {
        return loc == Routes.splash ? null : Routes.splash;
      }
      if (user.value != null) {
        // Signed in: keep away from the auth screens; admin-only areas guarded.
        if (loc == Routes.splash || loc == Routes.login || loc == Routes.setup) {
          return Routes.home;
        }
        final u = user.value!;
        if (!u.isAdmin) {
          // Admin-only areas (enforced again by Firestore rules).
          if (loc.startsWith('/accounts') || loc.startsWith('/projects') ||
              loc.startsWith('/audit') || loc.startsWith('/approvals') ||
              loc.startsWith('/purchases') || loc.startsWith('/custody') ||
              loc.startsWith('/stocktake')) {
            return Routes.home;
          }
          // Storekeeper adds/edits items and sees reports; technicians don't.
          if (!u.isStorekeeper &&
              (loc.startsWith('/reports') || loc.startsWith('/requests') ||
               loc == '/inventory/new' || loc.endsWith('/edit'))) {
            return Routes.home;
          }
          // "طلباتي" is the technician's purchase-request screen.
          if (u.isStorekeeper && loc.startsWith('/myrequests')) {
            return Routes.home;
          }
        }
        return null;
      }
      // Signed out.
      if (setup.isLoading) return loc == Routes.splash ? null : Routes.splash;
      final target = (setup.value ?? false) ? Routes.setup : Routes.login;
      return loc == target ? null : target;
    },
    routes: [
      GoRoute(
        path: Routes.splash,
        builder: (c, s) => Scaffold(
          body: Consumer(builder: (c, ref, _) {
            final u = ref.watch(currentUserProvider);
            return u.hasError
                ? ErrorView(
                    error: u.error!,
                    onRetry: () => ref.invalidate(currentUserProvider))
                : const LoadingView();
          }),
        ),
      ),
      GoRoute(path: Routes.login, builder: (c, s) => const LoginPage()),
      GoRoute(path: Routes.setup, builder: (c, s) => const SetupAdminPage()),
      GoRoute(path: '/scan', builder: (c, s) => const ScanPage()),
      ShellRoute(
        builder: (c, s, child) => AppShell(location: s.matchedLocation, child: child),
        routes: [
          GoRoute(path: Routes.home, builder: (c, s) => const DashboardPage()),
          GoRoute(
            path: '/inventory',
            builder: (c, s) => const InventoryPage(),
            routes: [
              GoRoute(path: 'new', builder: (c, s) => const ItemFormPage()),
              GoRoute(
                path: ':id',
                builder: (c, s) => ItemDetailPage(itemId: s.pathParameters['id']!),
                routes: [
                  GoRoute(
                      path: 'edit',
                      builder: (c, s) => ItemFormPage(itemId: s.pathParameters['id'])),
                ],
              ),
            ],
          ),
          GoRoute(path: '/quickout', builder: (c, s) => const QuickOutPage()),
          GoRoute(
              path: '/requests',
              builder: (c, s) => const RequestsAdminPage()),
          GoRoute(
              path: '/notifications',
              builder: (c, s) => const NotificationsPage()),
          GoRoute(
            path: '/myrequests',
            builder: (c, s) => const MyRequestsPage(),
            routes: [
              GoRoute(
                path: 'new',
                builder: (c, s) =>
                    NewRequestPage(existing: s.extra as PurchaseRequest?),
              ),
            ],
          ),
          GoRoute(
              path: '/purchases', builder: (c, s) => const PurchasesPage()),
          GoRoute(
              path: '/stocktake', builder: (c, s) => const StocktakePage()),
          GoRoute(path: '/audit', builder: (c, s) => const AuditPage()),
          GoRoute(
              path: '/approvals', builder: (c, s) => const ApprovalsPage()),
          GoRoute(path: '/custody', builder: (c, s) => const CustodyPage()),
          GoRoute(
              path: '/mycustody', builder: (c, s) => const MyCustodyPage()),
          GoRoute(path: '/movements', builder: (c, s) => const MovementsPage()),
          GoRoute(
            path: '/projects',
            builder: (c, s) => const ProjectsPage(),
            routes: [
              GoRoute(
                  path: ':id',
                  builder: (c, s) =>
                      ProjectReportPage(projectId: s.pathParameters['id']!)),
            ],
          ),
          GoRoute(path: '/reports', builder: (c, s) => const ReportsPage()),
          GoRoute(path: '/accounts', builder: (c, s) => const AccountsPage()),
        ],
      ),
    ],
  );
});
