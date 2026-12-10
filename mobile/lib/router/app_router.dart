import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../providers/app_providers.dart';
import '../screens/auth/login_screen.dart';
import '../screens/auth/register_screen.dart';
import '../screens/catalogue/catalogue_screen.dart';
import '../screens/dashboard/dashboard_screen.dart';
import '../screens/invoices/invoice_composer_screen.dart';
import '../screens/invoices/invoice_detail_screen.dart';
import '../screens/invoices/invoices_hub_screen.dart';
import '../screens/quotations/quotation_composer_screen.dart';
import '../screens/quotations/quotation_detail_screen.dart';
import '../screens/ledgers/ledgers_screen.dart';
import '../screens/payments/payments_screen.dart';
import '../screens/reports/reports_screen.dart';
import '../screens/settings/company_setup_screen.dart';
import '../screens/settings/settings_screen.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  final auth = ref.watch(authProvider);

  return GoRouter(
    initialLocation: '/',
    redirect: (context, state) {
      final loc = state.matchedLocation;
      if (auth.status == AuthStatus.loading) {
        return loc == '/splash' ? null : '/splash';
      }
      if (auth.status == AuthStatus.unauthenticated) {
        return (loc == '/login' || loc == '/register') ? null : '/login';
      }
      if (auth.noCompany) {
        return loc == '/setup-company' ? null : '/setup-company';
      }
      if (loc == '/splash' ||
          loc == '/login' ||
          loc == '/register' ||
          loc == '/setup-company') {
        return '/';
      }
      return null;
    },
    routes: [
      GoRoute(
        path: '/splash',
        builder: (_, _) =>
            const Scaffold(body: Center(child: CircularProgressIndicator())),
      ),
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      GoRoute(path: '/register', builder: (_, _) => const RegisterScreen()),
      GoRoute(
        path: '/setup-company',
        builder: (_, _) => const CompanySetupScreen(),
      ),
      ShellRoute(
        builder: (context, state, child) => _AppShell(child: child),
        routes: [
          GoRoute(path: '/', builder: (_, _) => const DashboardScreen()),
          GoRoute(
            path: '/invoices',
            builder: (_, _) => const InvoicesHubScreen(),
          ),
          GoRoute(path: '/ledgers', builder: (_, _) => const LedgersScreen()),
          GoRoute(
            path: '/catalogue',
            builder: (_, _) => const CatalogueScreen(),
          ),
          GoRoute(path: '/settings', builder: (_, _) => const SettingsScreen()),
        ],
      ),
      GoRoute(
        path: '/invoices/new',
        builder: (_, state) => InvoiceComposerScreen(
          voucherType: state.uri.queryParameters['type'] ?? 'sales',
        ),
      ),
      GoRoute(
        path: '/invoices/:id',
        builder: (_, state) => InvoiceDetailScreen(
          invoiceId: int.parse(state.pathParameters['id']!),
        ),
      ),
      GoRoute(
        path: '/invoices/:id/edit',
        builder: (_, state) => InvoiceComposerScreen(
          editInvoiceId: int.parse(state.pathParameters['id']!),
        ),
      ),
      GoRoute(
        path: '/quotations/new',
        builder: (_, state) => QuotationComposerScreen(
          documentType: state.uri.queryParameters['type'] ?? 'quotation',
        ),
      ),
      GoRoute(
        path: '/quotations/:id',
        builder: (_, state) => QuotationDetailScreen(
          quotationId: int.parse(state.pathParameters['id']!),
        ),
      ),
      GoRoute(
        path: '/quotations/:id/edit',
        builder: (_, state) => QuotationComposerScreen(
          editQuotationId: int.parse(state.pathParameters['id']!),
        ),
      ),
      GoRoute(path: '/payments', builder: (_, _) => const PaymentsScreen()),
      GoRoute(path: '/reports', builder: (_, _) => const ReportsScreen()),
    ],
  );
});

class _AppShell extends StatelessWidget {
  const _AppShell({required this.child});

  final Widget child;

  static int _indexForLocation(String loc) {
    if (loc.startsWith('/invoices')) return 1;
    if (loc.startsWith('/ledgers')) return 2;
    if (loc.startsWith('/catalogue')) return 3;
    if (loc.startsWith('/settings')) return 4;
    return 0;
  }

  static void _onDestinationSelected(BuildContext context, int i) {
    switch (i) {
      case 0:
        context.go('/');
      case 1:
        context.go('/invoices');
      case 2:
        context.go('/ledgers');
      case 3:
        context.go('/catalogue');
      case 4:
        context.go('/settings');
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = GoRouterState.of(context).matchedLocation;
    final idx = _indexForLocation(loc);
    final theme = Theme.of(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final isTablet = constraints.maxWidth >= 720;
        if (isTablet) {
          final extended = constraints.maxWidth >= 1040;
          return Scaffold(
            body: Row(
              children: [
                NavigationRail(
                  selectedIndex: idx,
                  extended: extended,
                  minWidth: 76,
                  backgroundColor: theme.navigationBarTheme.backgroundColor,
                  indicatorColor: theme.colorScheme.primaryContainer,
                  leading: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 16, 12, 12),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: const Color(0xFF0F172A),
                            borderRadius: BorderRadius.circular(9),
                          ),
                          alignment: Alignment.center,
                          child: const Text(
                            'Q',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w900,
                              fontSize: 18,
                            ),
                          ),
                        ),
                        if (extended) ...[
                          const SizedBox(width: 10),
                          Text(
                            'Q.I.L.T',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  onDestinationSelected: (i) =>
                      _onDestinationSelected(context, i),
                  destinations: const [
                    NavigationRailDestination(
                      icon: Icon(Icons.dashboard_outlined),
                      selectedIcon: Icon(Icons.dashboard),
                      label: Text('Overview'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.receipt_long_outlined),
                      selectedIcon: Icon(Icons.receipt_long),
                      label: Text('Sales'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.people_outline),
                      selectedIcon: Icon(Icons.people),
                      label: Text('Parties'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.inventory_2_outlined),
                      selectedIcon: Icon(Icons.inventory_2),
                      label: Text('Stock'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.settings_outlined),
                      selectedIcon: Icon(Icons.settings),
                      label: Text('Settings'),
                    ),
                  ],
                ),
                VerticalDivider(
                  width: 1,
                  thickness: 1,
                  color: theme.colorScheme.outlineVariant,
                ),
                Expanded(child: child),
              ],
            ),
          );
        }

        return Scaffold(
          body: child,
          bottomNavigationBar: NavigationBar(
            selectedIndex: idx,
            onDestinationSelected: (i) => _onDestinationSelected(context, i),
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.dashboard_outlined),
                selectedIcon: Icon(Icons.dashboard),
                label: 'Overview',
              ),
              NavigationDestination(
                icon: Icon(Icons.receipt_long_outlined),
                selectedIcon: Icon(Icons.receipt_long),
                label: 'Sales',
              ),
              NavigationDestination(
                icon: Icon(Icons.people_outline),
                selectedIcon: Icon(Icons.people),
                label: 'Parties',
              ),
              NavigationDestination(
                icon: Icon(Icons.inventory_2_outlined),
                selectedIcon: Icon(Icons.inventory_2),
                label: 'Stock',
              ),
              NavigationDestination(
                icon: Icon(Icons.settings_outlined),
                selectedIcon: Icon(Icons.settings),
                label: 'Settings',
              ),
            ],
          ),
        );
      },
    );
  }
}
