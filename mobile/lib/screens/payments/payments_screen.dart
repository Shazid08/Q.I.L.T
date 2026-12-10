import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_client.dart';
import '../../core/formatters.dart';
import '../../models/models.dart';
import '../../providers/app_providers.dart';
import '../../widgets/common.dart';

class PaymentsScreen extends ConsumerStatefulWidget {
  const PaymentsScreen({super.key});

  @override
  ConsumerState<PaymentsScreen> createState() => _PaymentsScreenState();
}

class _PaymentsScreenState extends ConsumerState<PaymentsScreen> {
  bool _loading = true;
  String? _error;
  List<Payment> _items = const [];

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
      final raw = await ref.read(apiClientProvider).get('/payments/') as List;
      final list = raw
          .whereType<Map<String, dynamic>>()
          .map(Payment.fromJson)
          .toList();
      if (mounted) setState(() => _items = list);
    } catch (err) {
      if (mounted) {
        setState(
          () => _error = extractApiError(err, 'Unable to load payments'),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _newPayment() async {
    List<Ledger> ledgers = const [];
    try {
      final raw =
          await ref
                  .read(apiClientProvider)
                  .get('/ledgers/', query: {'page': 1, 'page_size': 200})
              as Map<String, dynamic>;
      ledgers = (raw['items'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(Ledger.fromJson)
          .toList();
    } catch (_) {}

    if (!mounted) return;
    int? ledgerId = ledgers.firstOrNull?.id;
    String voucherType = 'receipt';
    String mode = 'UPI';
    final amountCtrl = TextEditingController();
    final refCtrl = TextEditingController();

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
          builder: (ctx, setModalState) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Record Payment / Receipt',
                style: Theme.of(
                  ctx,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 12),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'receipt', label: Text('Receipt (In)')),
                  ButtonSegment(value: 'payment', label: Text('Payment (Out)')),
                ],
                selected: {voucherType},
                onSelectionChanged: (s) =>
                    setModalState(() => voucherType = s.first),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<int>(
                initialValue: ledgerId,
                decoration: const InputDecoration(labelText: 'Party'),
                items: ledgers
                    .map(
                      (l) => DropdownMenuItem<int>(
                        value: l.id,
                        child: Text(l.name, overflow: TextOverflow.ellipsis),
                      ),
                    )
                    .toList(),
                onChanged: (v) => setModalState(() => ledgerId = v),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: amountCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(labelText: 'Amount *'),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: mode,
                decoration: const InputDecoration(labelText: 'Mode'),
                items: const ['UPI', 'Bank Transfer', 'Cash', 'Cheque', 'Card']
                    .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                    .toList(),
                onChanged: (v) => setModalState(() => mode = v ?? 'UPI'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: refCtrl,
                decoration: const InputDecoration(
                  labelText: 'Reference (optional)',
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                child: const Text('Save'),
              ),
            ],
          ),
        ),
      ),
    );
    if (ok != true || ledgerId == null) return;
    final amount = double.tryParse(amountCtrl.text.trim()) ?? 0;
    if (amount <= 0) return;

    try {
      await ref
          .read(apiClientProvider)
          .post(
            '/payments/',
            data: {
              'ledger_id': ledgerId,
              'voucher_type': voucherType,
              'amount': amount,
              'date': todayIsoDate(),
              'mode': mode,
              'reference': refCtrl.text.trim(),
            },
          );
      await _load();
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(extractApiError(err, 'Save failed'))),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final currency = ref.watch(authProvider).currencyCode;
    return Scaffold(
      appBar: AppBar(title: const Text('Payments & Receipts')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _newPayment,
        icon: const Icon(Icons.add),
        label: const Text('Record'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? ErrorStateView(message: _error!, onRetry: _load)
          : _items.isEmpty
          ? EmptyStateCard(
              title: 'No payments yet',
              message: 'Receipts and supplier payments will appear here.',
              action: FilledButton(
                onPressed: _newPayment,
                child: const Text('Record payment'),
              ),
            )
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 88),
                itemCount: _items.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (_, i) {
                  final p = _items[i];
                  return Card(
                    child: ListTile(
                      title: Row(
                        children: [
                          Expanded(
                            child: Text(
                              p.paymentNumber ?? '#${p.id}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Text(
                            formatMoney(p.amount, currency),
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ],
                      ),
                      subtitle: Text(
                        '${p.voucherType.toUpperCase()} · ${formatDateShort(p.date)} · ${p.mode ?? p.accountDisplayName ?? ''}',
                      ),
                      trailing: IconButton(
                        icon: const Icon(Icons.share_outlined),
                        tooltip: 'Share Receipt PDF',
                        onPressed: () => ref
                            .read(fileShareServiceProvider)
                            .shareEndpointFile(
                              path: '/payments/${p.id}/pdf',
                              fallbackFilename:
                                  '${p.paymentNumber ?? 'payment_${p.id}'}.pdf',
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
