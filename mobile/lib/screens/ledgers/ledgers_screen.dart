import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_client.dart';
import '../../core/formatters.dart';
import '../../models/models.dart';
import '../../providers/app_providers.dart';
import '../../widgets/common.dart';

class LedgersScreen extends ConsumerStatefulWidget {
  const LedgersScreen({super.key});

  @override
  ConsumerState<LedgersScreen> createState() => _LedgersScreenState();
}

class _LedgersScreenState extends ConsumerState<LedgersScreen> {
  final _searchCtrl = TextEditingController();
  String _partyFilter = 'all';
  bool _loading = true;
  String? _error;
  List<Ledger> _items = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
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
                    '/ledgers/',
                    query: {
                      'page': 1,
                      'page_size': 100,
                      if (_searchCtrl.text.trim().isNotEmpty)
                        'search': _searchCtrl.text.trim(),
                    },
                  )
              as Map<String, dynamic>;
      final list = (raw['items'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(Ledger.fromJson)
          .toList();
      if (mounted) setState(() => _items = list);
    } catch (err) {
      if (mounted) {
        setState(
          () => _error = extractApiError(err, 'Unable to load parties'),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openEditor([Ledger? existing]) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final phoneCtrl = TextEditingController(text: existing?.phoneNumber ?? '');
    final gstCtrl = TextEditingController(text: existing?.gst ?? '');
    final addrCtrl = TextEditingController(text: existing?.address ?? '');
    final emailCtrl = TextEditingController(text: existing?.email ?? '');
    String partyType = existing?.partyType ?? 'customer';

    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          MediaQuery.of(ctx).viewInsets.bottom + 20,
        ),
        child: StatefulBuilder(
          builder: (ctx, setModalState) => SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  existing == null ? 'Add Party' : 'Edit Party',
                  style: Theme.of(
                    ctx,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'customer', label: Text('Customer')),
                    ButtonSegment(value: 'supplier', label: Text('Supplier')),
                  ],
                  selected: {partyType},
                  onSelectionChanged: (s) =>
                      setModalState(() => partyType = s.first),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Party name *'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'Phone'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: gstCtrl,
                  decoration: const InputDecoration(labelText: 'GSTIN'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(labelText: 'Email'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: addrCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'Address'),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () => Navigator.of(ctx).pop(true),
                  child: Text(existing == null ? 'Create' : 'Save'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (ok != true || nameCtrl.text.trim().isEmpty) return;
    try {
      final api = ref.read(apiClientProvider);
      final body = {
        'name': nameCtrl.text.trim(),
        'address': addrCtrl.text.trim(),
        'gst': gstCtrl.text.trim().toUpperCase(),
        'pan': '',
        'party_type': partyType,
        'opening_balance': existing?.openingBalance ?? 0,
        'phone_number': phoneCtrl.text.trim(),
        'email': emailCtrl.text.trim(),
        'website': '',
        'bank_name': '',
        'branch_name': '',
        'account_name': '',
        'account_number': '',
        'ifsc_code': '',
      };
      if (existing == null) {
        await api.post('/ledgers/', data: body);
      } else {
        await api.put('/ledgers/${existing.id}', data: body);
      }
      await _load();
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(extractApiError(err, 'Save failed'))),
        );
      }
    }
  }

  void _openStatement(Ledger ledger) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            _LedgerStatementScreen(ledger: ledger, onEdit: () => _openEditor(ledger)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currency = ref.watch(authProvider).currencyCode;
    final visible = _partyFilter == 'all'
        ? _items
        : _items
              .where(
                (l) =>
                    (l.partyType ?? 'customer').toLowerCase() == _partyFilter,
              )
              .toList();

    return Scaffold(
      appBar: AppBar(title: const CompanySwitcherButton()),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openEditor(),
        icon: const Icon(Icons.person_add_outlined),
        label: const Text('Add Party'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
            child: TextField(
              controller: _searchCtrl,
              decoration: const InputDecoration(
                hintText: 'Search party, GSTIN, or phone...',
                prefixIcon: Icon(Icons.search),
              ),
              onSubmitted: (_) => _load(),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                for (final f in const [
                  ('all', 'All'),
                  ('customer', 'Customers'),
                  ('supplier', 'Suppliers'),
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      selected: _partyFilter == f.$1,
                      label: Text(f.$2),
                      onSelected: (_) => setState(() => _partyFilter = f.$1),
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
                : visible.isEmpty
                ? EmptyStateCard(
                    title: 'No parties',
                    message: 'Add your first customer or supplier.',
                    action: FilledButton(
                      onPressed: () => _openEditor(),
                      child: const Text('Add Party'),
                    ),
                  )
                : RefreshIndicator(
                    onRefresh: _load,
                    child: ListView.separated(
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 88),
                      itemCount: visible.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (_, i) {
                        final l = visible[i];
                        return Card(
                          child: ListTile(
                            onTap: () => _openStatement(l),
                            title: Text(
                              l.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            subtitle: Text(
                              [
                                if ((l.partyType ?? '').isNotEmpty)
                                  l.partyType!,
                                if (l.gst.isNotEmpty) l.gst,
                                if (l.phoneNumber.isNotEmpty) l.phoneNumber,
                              ].join(' · '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            trailing: l.balance != null
                                ? Text(
                                    formatMoney(l.balance, currency),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  )
                                : const Icon(Icons.chevron_right),
                          ),
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _LedgerStatementScreen extends ConsumerStatefulWidget {
  const _LedgerStatementScreen({required this.ledger, required this.onEdit});

  final Ledger ledger;
  final VoidCallback onEdit;

  @override
  ConsumerState<_LedgerStatementScreen> createState() =>
      _LedgerStatementScreenState();
}

class _LedgerStatementScreenState
    extends ConsumerState<_LedgerStatementScreen> {
  bool _loading = true;
  String? _error;
  Map<String, dynamic>? _statement;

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
      final raw = await ref
          .read(apiClientProvider)
          .get('/ledgers/${widget.ledger.id}/statement');
      if (mounted) setState(() => _statement = raw as Map<String, dynamic>);
    } catch (err) {
      if (mounted) {
        setState(
          () => _error = extractApiError(err, 'Unable to load statement'),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final currency = ref.watch(authProvider).currencyCode;
    final entries = (_statement?['entries'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.ledger.name),
        actions: [
          IconButton(
            onPressed: widget.onEdit,
            icon: const Icon(Icons.edit_outlined),
            tooltip: 'Edit',
          ),
          IconButton(
            onPressed: () => ref
                .read(fileShareServiceProvider)
                .shareEndpointFile(
                  path: '/ledgers/${widget.ledger.id}/statement/pdf',
                  fallbackFilename: 'statement_${widget.ledger.id}.pdf',
                ),
            icon: const Icon(Icons.picture_as_pdf_outlined),
            tooltip: 'Share Statement PDF',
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
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Closing Balance'),
                              const SizedBox(height: 4),
                              Text(
                                formatMoney(
                                  (_statement?['closing_balance'] as num?) ?? 0,
                                  currency,
                                ),
                                style: Theme.of(context).textTheme.titleLarge
                                    ?.copyWith(fontWeight: FontWeight.w800),
                              ),
                            ],
                          ),
                          Text(
                            '${_statement?['from_date'] ?? ''} → ${_statement?['to_date'] ?? ''}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  ...entries.map((e) {
                    final dr = ((e['debit'] as num?) ?? 0).toDouble();
                    final cr = ((e['credit'] as num?) ?? 0).toDouble();
                    return Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        title: Text((e['particulars'] as String?) ?? ''),
                        subtitle: Text(
                          '${formatDateShort(e['date'] as String?)} · ${e['reference_number'] ?? e['voucher_type'] ?? ''}',
                        ),
                        trailing: Text(
                          dr > 0
                              ? '+${formatMoney(dr, currency)}'
                              : '-${formatMoney(cr, currency)}',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: dr > 0
                                ? Theme.of(context).colorScheme.primary
                                : const Color(0xFF0F766E),
                          ),
                        ),
                      ),
                    );
                  }),
                ],
              ),
            ),
    );
  }
}
