import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api_client.dart';
import '../../core/formatters.dart';
import '../../models/models.dart';
import '../../providers/app_providers.dart';
import '../../widgets/common.dart';

class InvoicesHubScreen extends ConsumerStatefulWidget {
  const InvoicesHubScreen({super.key});

  @override
  ConsumerState<InvoicesHubScreen> createState() => _InvoicesHubScreenState();
}

class _InvoicesHubScreenState extends ConsumerState<InvoicesHubScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  final ValueNotifier<int> _refreshSignal = ValueNotifier<int>(0);

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 4, vsync: this);
    _tabs.addListener(_onTabChanged);
  }

  void _onTabChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _tabs.removeListener(_onTabChanged);
    _tabs.dispose();
    _refreshSignal.dispose();
    super.dispose();
  }

  Future<void> _pushAndRefresh(String route) async {
    await context.push(route);
    if (mounted) {
      _refreshSignal.value++;
    }
  }

  Future<void> _showCreateMenu({bool quotationFirst = false}) async {
    final chosenRoute = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                quotationFirst
                    ? 'Create Quotation / Proforma'
                    : 'Create Sales Document',
                style: Theme.of(sheetContext).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              if (!quotationFirst) ...[
                ListTile(
                  leading: const Icon(Icons.receipt_long_outlined),
                  title: const Text('Sales Invoice'),
                  subtitle: const Text('GST tax invoice for customers'),
                  onTap: () =>
                      Navigator.pop(sheetContext, '/invoices/new?type=sales'),
                ),
                ListTile(
                  leading: const Icon(Icons.inventory_2_outlined),
                  title: const Text('Purchase Bill'),
                  subtitle: const Text('Supplier inward bill & ITC'),
                  onTap: () => Navigator.pop(
                    sheetContext,
                    '/invoices/new?type=purchase',
                  ),
                ),
              ],
              ListTile(
                leading: const Icon(Icons.request_quote_outlined),
                title: const Text('Quotation'),
                subtitle: const Text('Formal price estimate with validity date'),
                onTap: () => Navigator.pop(
                  sheetContext,
                  '/quotations/new?type=quotation',
                ),
              ),
              ListTile(
                leading: const Icon(Icons.description_outlined),
                title: const Text('Proforma Invoice'),
                subtitle: const Text(
                  'Pre-payment bill convertible to sales invoice',
                ),
                onTap: () => Navigator.pop(
                  sheetContext,
                  '/quotations/new?type=proforma',
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (chosenRoute != null && mounted) {
      await _pushAndRefresh(chosenRoute);
    }
  }

  @override
  Widget build(BuildContext context) {
    final onQuotationsTab = _tabs.index == 1;
    final showFab = _tabs.index <= 1;
    return Scaffold(
      appBar: AppBar(
        title: const CompanySwitcherButton(),
        bottom: TabBar(
          controller: _tabs,
          isScrollable: true,
          tabs: const [
            Tab(text: 'Invoices'),
            Tab(text: 'Quotations'),
            Tab(text: 'Challans'),
            Tab(text: 'Credit Notes'),
          ],
        ),
      ),
      floatingActionButton: showFab
          ? FloatingActionButton.extended(
              onPressed: () =>
                  _showCreateMenu(quotationFirst: onQuotationsTab),
              icon: const Icon(Icons.add),
              label: Text(onQuotationsTab ? 'New Quote / Proforma' : 'New'),
            )
          : null,
      body: TabBarView(
        controller: _tabs,
        children: [
          _InvoicesTab(refreshSignal: _refreshSignal),
          _QuotationsTab(
            refreshSignal: _refreshSignal,
            onCreateQuotation: () =>
                _pushAndRefresh('/quotations/new?type=quotation'),
            onCreateProforma: () =>
                _pushAndRefresh('/quotations/new?type=proforma'),
          ),
          const _ChallansTab(),
          const _CreditNotesTab(),
        ],
      ),
    );
  }
}

class _InvoicesTab extends ConsumerStatefulWidget {
  const _InvoicesTab({required this.refreshSignal});

  final ValueNotifier<int> refreshSignal;

  @override
  ConsumerState<_InvoicesTab> createState() => _InvoicesTabState();
}

class _InvoicesTabState extends ConsumerState<_InvoicesTab> {
  final _searchCtrl = TextEditingController();
  String _voucherFilter = 'all';
  bool _loading = true;
  String? _error;
  List<Invoice> _items = const [];

  @override
  void initState() {
    super.initState();
    widget.refreshSignal.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    widget.refreshSignal.removeListener(_load);
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final query = <String, dynamic>{
        'page': 1,
        'page_size': 50,
        if (_voucherFilter == 'sales' || _voucherFilter == 'purchase')
          'voucher_type': _voucherFilter,
        if (_voucherFilter == 'unpaid') 'payment_status': 'unpaid',
        if (_voucherFilter == 'cancelled') 'include_cancelled': true,
        if (_searchCtrl.text.trim().isNotEmpty)
          'search': _searchCtrl.text.trim(),
      };
      final raw =
          await ref.read(apiClientProvider).get('/invoices/', query: query)
              as Map<String, dynamic>;
      final list = (raw['items'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(Invoice.fromJson)
          .toList();
      if (mounted) setState(() => _items = list);
    } catch (err) {
      if (mounted) {
        setState(() => _error = extractApiError(err, 'Unable to load bills'));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final currency = ref.watch(authProvider).currencyCode;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
          child: TextField(
            controller: _searchCtrl,
            decoration: InputDecoration(
              hintText: 'Search invoice #, customer, or item...',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _searchCtrl.text.isNotEmpty
                  ? IconButton(
                      onPressed: () {
                        _searchCtrl.clear();
                        _load();
                      },
                      icon: const Icon(Icons.clear),
                    )
                  : null,
            ),
            onSubmitted: (_) => _load(),
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              for (final f in const [
                ('all', 'All'),
                ('sales', 'Sales'),
                ('purchase', 'Purchase'),
                ('unpaid', 'Unpaid'),
                ('cancelled', 'With Cancelled'),
              ])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    selected: _voucherFilter == f.$1,
                    label: Text(f.$2),
                    onSelected: (_) {
                      setState(() => _voucherFilter = f.$1);
                      _load();
                    },
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
              ? ErrorStateView(message: _error!, onRetry: _load)
              : _items.isEmpty
              ? EmptyStateCard(
                  title: 'No bills found',
                  message: 'Create a sales invoice or adjust your filters.',
                  action: FilledButton(
                    onPressed: () => context.push('/invoices/new?type=sales'),
                    child: const Text('New Invoice'),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(12, 6, 12, 88),
                    itemCount: _items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (_, i) {
                      final inv = _items[i];
                      return Card(
                        child: ListTile(
                          onTap: () async {
                            await context.push('/invoices/${inv.id}');
                            _load();
                          },
                          title: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  inv.invoiceNumber ?? '#${inv.id}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              Text(
                                formatMoney(
                                  inv.totalAmount,
                                  inv.companyCurrencyCode ?? currency,
                                ),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                          subtitle: Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    '${inv.ledgerName ?? 'Walk-in'} · ${formatDateShort(inv.invoiceDate)}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                if (inv.isBillOfSupply) ...[
                                  const StatusPill('Bill of Supply'),
                                  const SizedBox(width: 4),
                                ],
                                StatusPill(
                                  inv.status == 'cancelled'
                                      ? 'Cancelled'
                                      : inv.paymentStatus.toUpperCase(),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
        ),
      ],
    );
  }
}

class _QuotationsTab extends ConsumerStatefulWidget {
  const _QuotationsTab({
    required this.refreshSignal,
    required this.onCreateQuotation,
    required this.onCreateProforma,
  });

  final ValueNotifier<int> refreshSignal;
  final VoidCallback onCreateQuotation;
  final VoidCallback onCreateProforma;

  @override
  ConsumerState<_QuotationsTab> createState() => _QuotationsTabState();
}

class _QuotationsTabState extends ConsumerState<_QuotationsTab> {
  bool _loading = true;
  String? _error;
  String _docFilter = 'all';
  List<Quotation> _items = const [];

  @override
  void initState() {
    super.initState();
    widget.refreshSignal.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    widget.refreshSignal.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final query = <String, dynamic>{
        'page': 1,
        'page_size': 50,
        if (_docFilter != 'all') 'document_type': _docFilter,
      };
      final raw =
          await ref.read(apiClientProvider).get('/quotations/', query: query)
              as Map<String, dynamic>;
      final list = (raw['items'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(Quotation.fromJson)
          .toList();
      if (mounted) setState(() => _items = list);
    } catch (err) {
      if (mounted) {
        setState(
          () => _error = extractApiError(err, 'Unable to load quotations'),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final currency = ref.watch(authProvider).currencyCode;
    return Column(
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
          child: Row(
            children: [
              for (final f in const [
                ('all', 'All'),
                ('quotation', 'Quotations'),
                ('proforma', 'Proforma Invoices'),
              ])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    label: Text(f.$2),
                    selected: _docFilter == f.$1,
                    onSelected: (_) {
                      setState(() => _docFilter = f.$1);
                      _load();
                    },
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
              ? ErrorStateView(message: _error!, onRetry: _load)
              : _items.isEmpty
              ? EmptyStateCard(
                  title: 'No quotations',
                  message:
                      'Create a formal Quotation or Proforma Invoice to share with customers.',
                  action: Wrap(
                    spacing: 8,
                    children: [
                      FilledButton.tonalIcon(
                        onPressed: widget.onCreateQuotation,
                        icon: const Icon(Icons.request_quote_outlined),
                        label: const Text('New Quotation'),
                      ),
                      FilledButton.icon(
                        onPressed: widget.onCreateProforma,
                        icon: const Icon(Icons.description_outlined),
                        label: const Text('New Proforma'),
                      ),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 88),
                    itemCount: _items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (_, i) {
                      final q = _items[i];
                      return Card(
                        child: ListTile(
                          onTap: () async {
                            await context.push('/quotations/${q.id}');
                            _load();
                          },
                          title: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  q.quotationNumber,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              Text(
                                formatMoney(q.totalAmount, currency),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                          subtitle: Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    '${q.isProforma ? 'Proforma' : 'Quotation'} · ${q.ledgerName ?? ''} · ${formatDateShort(q.quotationDate)}',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                StatusPill(q.displayStatus),
                              ],
                            ),
                          ),
                          trailing: IconButton(
                            icon: const Icon(Icons.share_outlined),
                            tooltip: 'Share PDF',
                            onPressed: () => ref
                                .read(fileShareServiceProvider)
                                .shareEndpointFile(
                                  path: '/quotations/${q.id}/pdf',
                                  fallbackFilename: '${q.quotationNumber}.pdf',
                                ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
        ),
      ],
    );
  }
}

class _ChallansTab extends ConsumerStatefulWidget {
  const _ChallansTab();

  @override
  ConsumerState<_ChallansTab> createState() => _ChallansTabState();
}

class _ChallansTabState extends ConsumerState<_ChallansTab> {
  bool _loading = true;
  String? _error;
  List<DeliveryChallan> _items = const [];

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
      final raw =
          await ref
                  .read(apiClientProvider)
                  .get(
                    '/delivery-challans/',
                    query: {'page': 1, 'page_size': 50},
                  )
              as Map<String, dynamic>;
      final list = (raw['items'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(DeliveryChallan.fromJson)
          .toList();
      if (mounted) setState(() => _items = list);
    } catch (err) {
      if (mounted) {
        setState(
          () => _error = extractApiError(
            err,
            'Unable to load delivery challans',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final currency = ref.watch(authProvider).currencyCode;
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) return ErrorStateView(message: _error!, onRetry: _load);
    if (_items.isEmpty) {
      return const EmptyStateCard(
        title: 'No delivery challans',
        message: 'Delivery challans appear here.',
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 88),
        itemCount: _items.length,
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (_, i) {
          final dc = _items[i];
          return Card(
            child: ListTile(
              title: Row(
                children: [
                  Expanded(
                    child: Text(
                      dc.challanNumber,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  Text(
                    formatMoney(dc.totalAmount, currency),
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ],
              ),
              subtitle: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${dc.ledgerName ?? ''} · ${dc.purposeLabel} · ${formatDateShort(dc.challanDate)}',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  StatusPill(dc.status),
                ],
              ),
              trailing: IconButton(
                icon: const Icon(Icons.share_outlined),
                tooltip: 'Share PDF',
                onPressed: () => ref
                    .read(fileShareServiceProvider)
                    .shareEndpointFile(
                      path: '/delivery-challans/${dc.id}/pdf',
                      fallbackFilename: '${dc.challanNumber}.pdf',
                    ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _CreditNotesTab extends ConsumerStatefulWidget {
  const _CreditNotesTab();

  @override
  ConsumerState<_CreditNotesTab> createState() => _CreditNotesTabState();
}

class _CreditNotesTabState extends ConsumerState<_CreditNotesTab> {
  bool _loading = true;
  String? _error;
  List<CreditNote> _items = const [];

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
      final raw =
          await ref
                  .read(apiClientProvider)
                  .get('/credit-notes/', query: {'page': 1, 'page_size': 50})
              as Map<String, dynamic>;
      final list = (raw['items'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(CreditNote.fromJson)
          .toList();
      if (mounted) setState(() => _items = list);
    } catch (err) {
      if (mounted) {
        setState(
          () => _error = extractApiError(err, 'Unable to load credit notes'),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final currency = ref.watch(authProvider).currencyCode;
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) return ErrorStateView(message: _error!, onRetry: _load);
    if (_items.isEmpty) {
      return const EmptyStateCard(
        title: 'No credit or debit notes',
        message: 'Credit and debit notes will appear here.',
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 88),
        itemCount: _items.length,
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (_, i) {
          final cn = _items[i];
          return Card(
            child: ListTile(
              title: Row(
                children: [
                  Expanded(
                    child: Text(
                      cn.creditNoteNumber,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  Text(
                    formatMoney(cn.totalAmount, currency),
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ],
              ),
              subtitle: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${cn.direction} · ${cn.creditNoteType} · ${formatDateShort(cn.creditNoteDate)}',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  StatusPill(cn.status),
                ],
              ),
              trailing: IconButton(
                icon: const Icon(Icons.share_outlined),
                tooltip: 'Share PDF',
                onPressed: () => ref
                    .read(fileShareServiceProvider)
                    .shareEndpointFile(
                      path: '/credit-notes/${cn.id}/pdf',
                      fallbackFilename: '${cn.creditNoteNumber}.pdf',
                    ),
              ),
            ),
          );
        },
      ),
    );
  }
}
