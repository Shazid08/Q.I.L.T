import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_client.dart';
import '../../core/formatters.dart';
import '../../providers/app_providers.dart';
import '../../widgets/common.dart';

class ReportsScreen extends ConsumerWidget {
  const ReportsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: const Text('Reports & GST')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _ReportTile(
            icon: Icons.analytics_outlined,
            title: 'Profit & Loss',
            subtitle: 'Margins by product, month, and customer',
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const _ReportDetailScreen(kind: 'pl'),
              ),
            ),
          ),
          const SizedBox(height: 10),
          _ReportTile(
            icon: Icons.menu_book_outlined,
            title: 'Day Book',
            subtitle: 'Chronological sales, purchases, payments & PDF/CSV',
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const _ReportDetailScreen(kind: 'daybook'),
              ),
            ),
          ),
          const SizedBox(height: 10),
          _ReportTile(
            icon: Icons.receipt_long_outlined,
            title: 'Tax Ledger',
            subtitle: 'Output GST, Input Credit & Net Liability',
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const _ReportDetailScreen(kind: 'tax_ledger'),
              ),
            ),
          ),
          const SizedBox(height: 10),
          _ReportTile(
            icon: Icons.fact_check_outlined,
            title: 'GSTR-1 Return',
            subtitle: 'B2B / B2C / HSN summary, validation & JSON/CSV/PDF export',
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const _ReportDetailScreen(kind: 'gstr1'),
              ),
            ),
          ),
          const SizedBox(height: 10),
          _ReportTile(
            icon: Icons.summarize_outlined,
            title: 'GSTR-3B Summary',
            subtitle: '3.1 outward supplies, ITC & tax payable set-off',
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const _ReportDetailScreen(kind: 'gstr3b'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReportTile extends StatelessWidget {
  const _ReportTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        leading: Icon(icon, color: Theme.of(context).colorScheme.primary),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}

class _ReportDetailScreen extends ConsumerStatefulWidget {
  const _ReportDetailScreen({required this.kind});

  final String kind;

  @override
  ConsumerState<_ReportDetailScreen> createState() =>
      _ReportDetailScreenState();
}

class _ReportDetailScreenState extends ConsumerState<_ReportDetailScreen> {
  bool _loading = true;
  String? _error;
  Map<String, dynamic>? _data;
  Map<String, dynamic>? _gstr1Validation;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final api = ref.read(apiClientProvider);
      switch (widget.kind) {
        case 'pl':
          _data =
              await api.get('/analytics/profit-loss') as Map<String, dynamic>;
          break;
        case 'daybook':
          _data = await api.get('/ledgers/day-book') as Map<String, dynamic>;
          break;
        case 'tax_ledger':
          _data =
              await api.get('/ledgers/tax-ledger/') as Map<String, dynamic>;
          break;
        case 'gstr1':
          _data =
              await api.get('/ledgers/tax-ledger/gstr1/summary')
                  as Map<String, dynamic>;
          _gstr1Validation =
              await api.get('/ledgers/tax-ledger/gstr1/validate')
                  as Map<String, dynamic>;
          break;
        case 'gstr3b':
          _data =
              await api.get('/ledgers/tax-ledger/gstr3b')
                  as Map<String, dynamic>;
          break;
      }
    } catch (err) {
      _error = extractApiError(err, 'Unable to load report');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String get _title => switch (widget.kind) {
    'pl' => 'Profit & Loss',
    'daybook' => 'Day Book',
    'tax_ledger' => 'Tax Ledger',
    'gstr1' => 'GSTR-1 Return',
    'gstr3b' => 'GSTR-3B Summary',
    _ => 'Report',
  };

  @override
  Widget build(BuildContext context) {
    final currency = ref.watch(authProvider).currencyCode;
    return Scaffold(
      appBar: AppBar(
        title: Text(_title),
        actions: [
          if (widget.kind == 'daybook')
            IconButton(
              onPressed: () => ref
                  .read(fileShareServiceProvider)
                  .shareEndpointFile(
                    path: '/ledgers/day-book/pdf',
                    fallbackFilename: 'day_book.pdf',
                  ),
              icon: const Icon(Icons.picture_as_pdf_outlined),
            ),
          if (widget.kind == 'tax_ledger')
            IconButton(
              onPressed: () => ref
                  .read(fileShareServiceProvider)
                  .shareEndpointFile(
                    path: '/ledgers/tax-ledger/pdf',
                    fallbackFilename: 'tax_ledger.pdf',
                  ),
              icon: const Icon(Icons.picture_as_pdf_outlined),
            ),
          if (widget.kind == 'gstr1')
            PopupMenuButton<String>(
              icon: const Icon(Icons.download_outlined),
              onSelected: (fmt) {
                final share = ref.read(fileShareServiceProvider);
                if (fmt == 'json') {
                  share.shareEndpointFile(
                    path: '/ledgers/tax-ledger/gstr1/export-json',
                    fallbackFilename: 'gstr1.json',
                  );
                } else if (fmt == 'csv') {
                  share.shareEndpointFile(
                    path: '/ledgers/tax-ledger/gstr1/export-csv',
                    fallbackFilename: 'gstr1.csv',
                  );
                } else {
                  share.shareEndpointFile(
                    path: '/ledgers/tax-ledger/gstr1/export-pdf',
                    fallbackFilename: 'gstr1.pdf',
                  );
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'json', child: Text('Export JSON')),
                PopupMenuItem(value: 'csv', child: Text('Export CSV')),
                PopupMenuItem(value: 'pdf', child: Text('Export PDF')),
              ],
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? ErrorStateView(message: _error!, onRetry: _load)
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: _buildBody(context, currency),
              ),
            ),
    );
  }

  List<Widget> _buildBody(BuildContext context, String currency) {
    final d = _data ?? const <String, dynamic>{};
    switch (widget.kind) {
      case 'pl':
        final totals = (d['totals'] as Map?) ?? const {};
        return [
          _SummaryCard(
            title: 'Profit & Loss Totals',
            rows: [
              ('Revenue', formatMoney(totals['revenue'] as num?, currency)),
              ('Cost', formatMoney(totals['cost'] as num?, currency)),
              (
                'Gross Profit',
                formatMoney(totals['gross_profit'] as num?, currency),
              ),
            ],
          ),
        ];
      case 'daybook':
        final entries = (d['entries'] as List? ?? const [])
            .whereType<Map<String, dynamic>>()
            .toList();
        return [
          _SummaryCard(
            title: 'Day Book Totals',
            rows: [
              (
                'Total Debit',
                formatMoney(d['total_debit'] as num?, currency),
              ),
              (
                'Total Credit',
                formatMoney(d['total_credit'] as num?, currency),
              ),
              ('Entries', '${entries.length}'),
            ],
          ),
          const SizedBox(height: 12),
          ...entries.take(60).map((e) {
            final dr = (e['debit'] as num?) ?? 0;
            final cr = (e['credit'] as num?) ?? 0;
            return Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                title: Text((e['ledger_name'] as String?) ?? ''),
                subtitle: Text(
                  '${formatDateShort(e['date'] as String?)} · ${e['particulars'] ?? ''}',
                ),
                trailing: Text(
                  dr > 0
                      ? 'Dr ${formatMoney(dr, currency)}'
                      : 'Cr ${formatMoney(cr, currency)}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            );
          }),
        ];
      case 'tax_ledger':
        final liab = (d['liability'] as Map?) ?? const {};
        return [
          _SummaryCard(
            title: 'Net GST Liability',
            rows: [
              (
                'Output Tax',
                formatMoney(liab['output_tax'] as num?, currency),
              ),
              (
                'Input Credit',
                formatMoney(liab['input_credit'] as num?, currency),
              ),
              ('Payable', formatMoney(liab['payable'] as num?, currency)),
              (
                'ITC Carried Forward',
                formatMoney(liab['credit_carried_forward'] as num?, currency),
              ),
            ],
          ),
        ];
      case 'gstr1':
        final v = _gstr1Validation ?? const {};
        final b2b = (d['b2b'] as Map?) ?? const {};
        final b2cs = (d['b2cs'] as Map?) ?? const {};
        return [
          _SummaryCard(
            title: 'Validation & Summary',
            rows: [
              ('Status', ((v['status'] as String?) ?? 'unknown').toUpperCase()),
              ('Valid Invoices', '${v['valid_invoices'] ?? 0}'),
              ('Invalid Invoices', '${v['invalid_invoices'] ?? 0}'),
              (
                'B2B Taxable',
                formatMoney(b2b['taxable_value'] as num?, currency),
              ),
              (
                'B2CS Taxable',
                formatMoney(b2cs['taxable_value'] as num?, currency),
              ),
            ],
          ),
        ];
      case 'gstr3b':
        final setOff = (d['set_off'] as Map?) ?? const {};
        return [
          _SummaryCard(
            title: 'GSTR-3B Set-off',
            rows: [
              (
                'Total Payable',
                formatMoney(setOff['total_payable'] as num?, currency),
              ),
              (
                'ITC Carried Forward',
                formatMoney(
                  setOff['total_credit_carried_forward'] as num?,
                  currency,
                ),
              ),
            ],
          ),
        ];
      default:
        return const [];
    }
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.title, required this.rows});

  final String title;
  final List<(String, String)> rows;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            const Divider(height: 20),
            ...rows.map(
              (r) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(r.$1),
                    Text(
                      r.$2,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
