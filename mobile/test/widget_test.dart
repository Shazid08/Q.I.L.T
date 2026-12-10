import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:qilt_mobile/core/config.dart';
import 'package:qilt_mobile/core/formatters.dart';
import 'package:qilt_mobile/core/theme.dart';
import 'package:qilt_mobile/models/models.dart';
import 'package:qilt_mobile/screens/auth/login_screen.dart';
import 'package:qilt_mobile/screens/invoices/invoice_composer_screen.dart';

void main() {
  test('AppConfig.normalizeApiBaseUrl appends /api to bare origin', () {
    expect(
      AppConfig.normalizeApiBaseUrl('https://qiltb-api.onrender.com'),
      'https://qiltb-api.onrender.com/api',
    );
    expect(
      AppConfig.normalizeApiBaseUrl('https://qiltb-api.onrender.com/api/'),
      'https://qiltb-api.onrender.com/api',
    );
  });

  test('Company models prefer non-blank nickname for displayName', () {
    final withNick = CompanyListItem.fromJson({
      'id': 1,
      'name': 'Shazid Book Depot Pvt Ltd',
      'nickname': '  Main Branch  ',
      'gst': '29ABCDE1234F1Z5',
      'currency_code': 'INR',
      'is_active': true,
    });
    expect(withNick.displayName, 'Main Branch');

    final noNick = CompanyListItem.fromJson({
      'id': 2,
      'name': 'Shazid Book Depot Pvt Ltd',
      'nickname': '   ',
      'gst': '',
      'is_active': true,
    });
    expect(noNick.displayName, 'Shazid Book Depot Pvt Ltd');
  });

  test('Invoice composer defaults GST rate to 18% and includes GST slabs', () {
    expect(kDefaultInvoiceGstRate, 18);
    expect(kInvoiceGstSlabs, containsAll([0, 5, 12, 18, 28]));
  });

  test('formatMoney formats INR cleanly', () {
    expect(formatMoney(1500, 'INR'), contains('1,500.00'));
  });

  testWidgets('LoginScreen shows Google OAuth and email/password fields', (
    tester,
  ) async {
    await tester.pumpWidget(
      const ProviderScope(child: MaterialApp(home: LoginScreen())),
    );
    expect(find.text('Continue with Google'), findsOneWidget);
    expect(find.text('Sign in'), findsAtLeastNWidgets(1));
  });

  test('Quotation.fromJson parses quotation and proforma documents with items', () {
    final quotation = Quotation.fromJson({
      'id': 11,
      'quotation_number': 'QTN-2026-001',
      'document_type': 'quotation',
      'quotation_date': '2026-12-08',
      'valid_until': '2026-12-20',
      'ledger_id': 4,
      'ledger_name': 'Acme Traders',
      'total_amount': '1180.00',
      'status': 'open',
      'items': [
        {
          'id': 1,
          'product_id': 7,
          'product_name': 'Accounting Service',
          'quantity': 1,
          'unit_price': 1000,
          'gst_rate': 18,
          'line_total': 1180,
        },
      ],
    });
    expect(quotation.isProforma, isFalse);
    expect(quotation.displayStatus, 'open');
    expect(quotation.items, hasLength(1));
    expect(quotation.items.first.productName, 'Accounting Service');

    final proforma = Quotation.fromJson({
      'id': 12,
      'quotation_number': 'PI-2026-001',
      'document_type': 'proforma',
      'quotation_date': '2026-12-08',
      'ledger_id': 5,
      'ledger_name': 'Beta Corp',
      'total_amount': '2360.00',
      'status': 'open',
      'is_expired': false,
      'converted_invoice_id': 99,
    });
    expect(proforma.isProforma, isTrue);
    expect(proforma.convertedInvoiceId, 99);
  });

  test('QiltTheme exposes crisp light and dark palettes', () {
    final light = QiltTheme.light();
    final dark = QiltTheme.dark();
    expect(light.colorScheme.primary, QiltTheme.cobaltPrimary);
    expect(light.scaffoldBackgroundColor, const Color(0xFFF1F5F9));
    expect(dark.scaffoldBackgroundColor, const Color(0xFF0B1120));
  });

  testWidgets('Switching between QiltTheme light and dark animates cleanly', (
    tester,
  ) async {
    var mode = ThemeMode.light;
    late StateSetter outerSetState;
    await tester.pumpWidget(
      StatefulBuilder(
        builder: (context, setState) {
          outerSetState = setState;
          return MaterialApp(
            theme: QiltTheme.light(),
            darkTheme: QiltTheme.dark(),
            themeMode: mode,
            home: Scaffold(
              body: Column(
                children: [
                  SegmentedButton<ThemeMode>(
                    segments: const [
                      ButtonSegment(
                        value: ThemeMode.light,
                        label: Text('Light'),
                      ),
                      ButtonSegment(
                        value: ThemeMode.dark,
                        label: Text('Dark'),
                      ),
                    ],
                    selected: {mode},
                    onSelectionChanged: (_) {},
                  ),
                  OutlinedButton.icon(
                    onPressed: () {},
                    icon: const Icon(Icons.logout),
                    label: const Text('Sign out'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.red,
                    ),
                  ),
                  FilledButton(onPressed: () {}, child: const Text('Save')),
                  FilterChip(
                    label: const Text('All'),
                    selected: true,
                    onSelected: (_) {},
                  ),
                ],
              ),
              bottomNavigationBar: NavigationBar(
                selectedIndex: 0,
                destinations: const [
                  NavigationDestination(
                    icon: Icon(Icons.dashboard),
                    label: 'Overview',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.receipt_long),
                    label: 'Sales',
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );

    outerSetState(() => mode = ThemeMode.dark);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpAndSettle();

    outerSetState(() => mode = ThemeMode.light);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();
  });
}
