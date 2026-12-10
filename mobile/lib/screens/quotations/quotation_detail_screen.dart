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

class QuotationDetailScreen extends ConsumerStatefulWidget {
  const QuotationDetailScreen({super.key, required this.quotationId});

  final int quotationId;

  @override
  ConsumerState<QuotationDetailScreen> createState() =>
      _QuotationDetailScreenState();
}

class _QuotationDetailScreenState extends ConsumerState<QuotationDetailScreen> {
  bool _loading = true;
  bool _busy = false;
  String? _error;
  Quotation? _q;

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
          .get('/quotations/${widget.quotationId}');
      if (mounted) {
        setState(() => _q = Quotation.fromJson(raw as Map<String, dynamic>));
      }
    } catch (err) {
      if (mounted) {
        setState(
          () => _error = extractApiError(err, 'Unable to load quotation'),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _convertToInvoice() async {
    final q = _q;
    if (q == null) return;
    setState(() => _busy = true);
    try {
      final api = ref.read(apiClientProvider);
      final draft =
          await api.get('/quotations/${q.id}/conversion-draft')
              as Map<String, dynamic>;
      final createdRaw =
          await api.post('/quotations/${q.id}/convert', data: draft['invoice'])
              as Map<String, dynamic>;
      final created = Invoice.fromJson(createdRaw);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Converted to ${created.invoiceNumber ?? 'Invoice #${created.id}'}',
            ),
          ),
        );
        context.go('/invoices/${created.id}');
      }
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(extractApiError(err, 'Conversion failed'))),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _setStatus(String status) async {
    final q = _q;
    if (q == null) return;
    setState(() => _busy = true);
    try {
      if (status == 'cancelled') {
        await ref.read(apiClientProvider).post('/quotations/${q.id}/cancel');
      } else {
        await ref
            .read(apiClientProvider)
            .post('/quotations/${q.id}/status', data: {'status': status});
      }
      await _load();
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(extractApiError(err, 'Status update failed'))),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _sharePublicLink() async {
    final q = _q;
    if (q == null) return;
    try {
      final res =
          await ref
                  .read(apiClientProvider)
                  .post(
                    '/share/',
                    data: {'resource_type': 'quotation', 'resource_id': q.id},
                  )
              as Map<String, dynamic>;
      final url = (res['url'] as String?) ?? '';
      if (url.isNotEmpty) {
        final origin = mounted
            ? FileShareService.originFromContext(context)
            : FileShareService.defaultShareOrigin;
        await SharePlus.instance.share(
          ShareParams(
            text: '${q.quotationNumber}: $url',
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

  @override
  Widget build(BuildContext context) {
    final currency = ref.watch(authProvider).currencyCode;
    final q = _q;
    final canEdit =
        q != null &&
        q.displayStatus != 'converted' &&
        q.displayStatus != 'cancelled';

    return Scaffold(
      appBar: AppBar(
        title: Text(q?.quotationNumber ?? 'Quotation #${widget.quotationId}'),
        actions: [
          if (q != null) ...[
            IconButton(
              onPressed: () => ref
                  .read(fileShareServiceProvider)
                  .shareEndpointFile(
                    path: '/quotations/${q.id}/pdf',
                    fallbackFilename: '${q.quotationNumber}.pdf',
                    sharePositionOrigin: FileShareService.originFromContext(
                      context,
                    ),
                  ),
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
                  await context.push('/quotations/${q.id}/edit');
                  _load();
                } else {
                  await _setStatus(v);
                }
              },
              itemBuilder: (_) => [
                if (canEdit)
                  const PopupMenuItem(value: 'edit', child: Text('Edit')),
                if (canEdit)
                  const PopupMenuItem(
                    value: 'accepted',
                    child: Text('Mark accepted'),
                  ),
                if (canEdit)
                  const PopupMenuItem(
                    value: 'declined',
                    child: Text('Mark declined'),
                  ),
                if (canEdit)
                  const PopupMenuItem(
                    value: 'cancelled',
                    child: Text('Cancel'),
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
                                  q!.ledgerName ?? 'Customer',
                                  style: Theme.of(context).textTheme.titleMedium
                                      ?.copyWith(fontWeight: FontWeight.w700),
                                ),
                              ),
                              StatusPill(
                                q.documentType == 'proforma'
                                    ? 'PROFORMA'
                                    : 'QUOTATION',
                              ),
                              const SizedBox(width: 6),
                              StatusPill(q.displayStatus.toUpperCase()),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Date: ${formatDateShort(q.quotationDate)}${q.validUntil != null ? ' · Valid until: ${formatDateShort(q.validUntil)}' : ''}',
                          ),
                          const Divider(height: 22),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text('Taxable'),
                              Text(formatMoney(q.taxableAmount, currency)),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text('GST'),
                              Text(formatMoney(q.totalTaxAmount, currency)),
                            ],
                          ),
                          const Divider(height: 18),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'Total',
                                style: TextStyle(fontWeight: FontWeight.w800),
                              ),
                              Text(
                                formatMoney(q.totalAmount, currency),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (q.convertedInvoiceId != null) ...[
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: () =>
                          context.push('/invoices/${q.convertedInvoiceId}'),
                      icon: const Icon(Icons.receipt_long_outlined),
                      label: const Text('Open converted invoice'),
                    ),
                  ] else if (canEdit) ...[
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: _busy ? null : _convertToInvoice,
                      icon: const Icon(Icons.transform),
                      label: Text(
                        _busy ? 'Converting...' : 'Convert to Sales Invoice',
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Text(
                    'Items (${q.items.length})',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Card(
                    child: Column(
                      children: q.items
                          .map(
                            (item) => ListTile(
                              title: Text(
                                item.productName ??
                                    'Product #${item.productId}',
                              ),
                              subtitle: Text(
                                '${formatQty(item.quantity)} × ${formatMoney(item.unitPrice, currency)} · GST ${item.gstRate.toStringAsFixed(item.gstRate % 1 == 0 ? 0 : 1)}%',
                              ),
                              trailing: Text(
                                formatMoney(item.lineTotal, currency),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          )
                          .toList(),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}
