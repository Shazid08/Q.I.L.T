import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/api_client.dart';
import '../../core/formatters.dart';
import '../../models/models.dart';
import '../../providers/app_providers.dart';
import '../../services/file_share_service.dart';
import '../../widgets/common.dart';

class InvoiceDetailScreen extends ConsumerStatefulWidget {
  const InvoiceDetailScreen({super.key, required this.invoiceId});

  final int invoiceId;

  @override
  ConsumerState<InvoiceDetailScreen> createState() =>
      _InvoiceDetailScreenState();
}

class _InvoiceDetailScreenState extends ConsumerState<InvoiceDetailScreen> {
  bool _loading = true;
  String? _error;
  Invoice? _invoice;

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
          .get('/invoices/${widget.invoiceId}');
      if (mounted) {
        setState(() => _invoice = Invoice.fromJson(raw as Map<String, dynamic>));
      }
    } catch (err) {
      if (mounted) {
        setState(
          () => _error = extractApiError(err, 'Unable to load invoice details'),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _sharePdf() async {
    final inv = _invoice;
    if (inv == null) return;
    try {
      await ref
          .read(fileShareServiceProvider)
          .shareEndpointFile(
            path: '/invoices/${inv.id}/pdf',
            fallbackFilename: '${inv.invoiceNumber ?? 'invoice-${inv.id}'}.pdf',
            subject: inv.invoiceNumber ?? 'Invoice #${inv.id}',
            sharePositionOrigin: FileShareService.originFromContext(context),
          );
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(extractApiError(err, 'PDF download failed'))),
        );
      }
    }
  }

  Future<void> _sharePublicLink() async {
    final inv = _invoice;
    if (inv == null) return;
    try {
      final res =
          await ref
                  .read(apiClientProvider)
                  .post(
                    '/share/',
                    data: {'resource_type': 'invoice', 'resource_id': inv.id},
                  )
              as Map<String, dynamic>;
      final url = (res['url'] as String?) ?? '';
      if (url.isNotEmpty) {
        final origin = mounted
            ? FileShareService.originFromContext(context)
            : FileShareService.defaultShareOrigin;
        await SharePlus.instance.share(
          ShareParams(
            text: 'Invoice ${inv.invoiceNumber ?? '#${inv.id}'}: $url',
            sharePositionOrigin: origin,
          ),
        );
      }
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(extractApiError(err, 'Could not create share link')),
          ),
        );
      }
    }
  }

  Future<void> _recordPaymentDialog() async {
    final inv = _invoice;
    if (inv == null || inv.ledgerId == null) return;
    final amountCtrl = TextEditingController(
      text: inv.remainingAmount.toStringAsFixed(2),
    );
    final refCtrl = TextEditingController();
    String mode = 'UPI';

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: Text(
            inv.voucherType == 'purchase' ? 'Record Payment' : 'Record Receipt',
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: amountCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(labelText: 'Amount'),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: mode,
                decoration: const InputDecoration(labelText: 'Mode'),
                items: const ['UPI', 'Bank Transfer', 'Cash', 'Cheque', 'Card']
                    .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                    .toList(),
                onChanged: (v) => setModalState(() => mode = v ?? 'UPI'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: refCtrl,
                decoration: const InputDecoration(
                  labelText: 'Reference (optional)',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;

    final amount = double.tryParse(amountCtrl.text.trim()) ?? 0;
    if (amount <= 0) return;
    try {
      await ref
          .read(apiClientProvider)
          .post(
            '/payments/',
            data: {
              'ledger_id': inv.ledgerId,
              'voucher_type': inv.voucherType == 'purchase'
                  ? 'payment'
                  : 'receipt',
              'amount': amount,
              'date': todayIsoDate(),
              'mode': mode,
              'reference': refCtrl.text.trim(),
              'invoice_allocations': [
                {'invoice_id': inv.id, 'allocated_amount': amount},
              ],
            },
          );
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Payment recorded')));
        await _load();
      }
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(extractApiError(err, 'Payment failed'))),
        );
      }
    }
  }

  Future<void> _toggleCancel() async {
    final inv = _invoice;
    if (inv == null) return;
    try {
      if (inv.status == 'cancelled') {
        await ref.read(apiClientProvider).post('/invoices/${inv.id}/restore');
      } else {
        await ref.read(apiClientProvider).delete('/invoices/${inv.id}');
      }
      await _load();
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(extractApiError(err, 'Action failed'))),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final currency =
        _invoice?.companyCurrencyCode ?? ref.watch(authProvider).currencyCode;
    return Scaffold(
      appBar: AppBar(
        title: Text(_invoice?.invoiceNumber ?? 'Invoice #${widget.invoiceId}'),
        actions: [
          if (_invoice != null) ...[
            IconButton(
              onPressed: _sharePdf,
              icon: const Icon(Icons.picture_as_pdf_outlined),
              tooltip: 'Share PDF',
            ),
            IconButton(
              onPressed: _sharePublicLink,
              icon: const Icon(Icons.link),
              tooltip: 'Share link',
            ),
            PopupMenuButton<String>(
              onSelected: (v) async {
                if (v == 'edit') {
                  await context.push('/invoices/${_invoice!.id}/edit');
                  _load();
                } else if (v == 'cancel') {
                  await _toggleCancel();
                }
              },
              itemBuilder: (_) => [
                if (_invoice!.status != 'cancelled')
                  const PopupMenuItem(value: 'edit', child: Text('Edit bill')),
                PopupMenuItem(
                  value: 'cancel',
                  child: Text(
                    _invoice!.status == 'cancelled'
                        ? 'Restore bill'
                        : 'Cancel bill',
                  ),
                ),
              ],
            ),
          ],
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
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  _invoice!.ledgerName ?? 'Customer',
                                  style: Theme.of(context).textTheme.titleMedium
                                      ?.copyWith(fontWeight: FontWeight.w700),
                                ),
                              ),
                              if (_invoice!.isBillOfSupply) ...[
                                const StatusPill('Bill of Supply'),
                                const SizedBox(width: 6),
                              ],
                              StatusPill(
                                _invoice!.status == 'cancelled'
                                    ? 'Cancelled'
                                    : _invoice!.paymentStatus.toUpperCase(),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Date: ${formatDateShort(_invoice!.invoiceDate)} · Due: ${formatDateShort(_invoice!.dueDate)}',
                          ),
                          if ((_invoice!.ledgerGst ?? '').isNotEmpty)
                            Text('GSTIN: ${_invoice!.ledgerGst}'),
                          const Divider(height: 24),
                          _RowLine(
                            'Taxable',
                            formatMoney(_invoice!.taxableAmount, currency),
                          ),
                          if (!_invoice!.isBillOfSupply) ...[
                            if (_invoice!.cgstAmount > 0)
                              _RowLine(
                                'CGST',
                                formatMoney(_invoice!.cgstAmount, currency),
                              ),
                            if (_invoice!.sgstAmount > 0)
                              _RowLine(
                                'SGST',
                                formatMoney(_invoice!.sgstAmount, currency),
                              ),
                            if (_invoice!.igstAmount > 0)
                              _RowLine(
                                'IGST',
                                formatMoney(_invoice!.igstAmount, currency),
                              ),
                          ],
                          if (_invoice!.roundOffAmount != 0)
                            _RowLine(
                              'Round off',
                              formatMoney(_invoice!.roundOffAmount, currency),
                            ),
                          const Divider(height: 20),
                          _RowLine(
                            'Total',
                            formatMoney(_invoice!.totalAmount, currency),
                            bold: true,
                          ),
                          _RowLine(
                            'Paid',
                            formatMoney(_invoice!.paidAmount, currency),
                          ),
                          _RowLine(
                            'Remaining',
                            formatMoney(_invoice!.remainingAmount, currency),
                            bold: true,
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (_invoice!.status != 'cancelled' &&
                      _invoice!.remainingAmount > 0 &&
                      _invoice!.ledgerId != null) ...[
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: _recordPaymentDialog,
                      icon: const Icon(Icons.payments_outlined),
                      label: Text(
                        _invoice!.voucherType == 'purchase'
                            ? 'Record payment'
                            : 'Record receipt',
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  Text(
                    'Line Items (${_invoice!.items.length})',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Card(
                    child: Column(
                      children: _invoice!.items.map((item) {
                        return ListTile(
                          title: Text(
                            item.productName ?? 'Product #${item.productId}',
                          ),
                          subtitle: Text(
                            '${formatQty(item.quantity)} × ${formatMoney(item.unitPrice, currency)} · GST ${item.gstRate.toStringAsFixed(item.gstRate % 1 == 0 ? 0 : 2)}%',
                          ),
                          trailing: Text(
                            formatMoney(item.lineTotal, currency),
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}

class _RowLine extends StatelessWidget {
  const _RowLine(this.label, this.value, {this.bold = false});

  final String label;
  final String value;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final style = bold
        ? const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)
        : null;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(child: Text(label, style: style)),
          Text(value, style: style),
        ],
      ),
    );
  }
}
