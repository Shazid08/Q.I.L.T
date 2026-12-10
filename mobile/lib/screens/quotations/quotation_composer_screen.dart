import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_client.dart';
import '../../core/formatters.dart';
import '../../models/models.dart';
import '../../providers/app_providers.dart';
import '../../widgets/quick_create_dialogs.dart';

class _QuotationLine {
  _QuotationLine({this.product, this.quantity = 1, this.unitPrice = 0});

  Product? product;
  double quantity;
  double unitPrice;
}

class QuotationComposerScreen extends ConsumerStatefulWidget {
  const QuotationComposerScreen({
    super.key,
    this.documentType = 'quotation',
    this.editQuotationId,
  });

  final String documentType;
  final int? editQuotationId;

  @override
  ConsumerState<QuotationComposerScreen> createState() =>
      _QuotationComposerScreenState();
}

class _QuotationComposerScreenState
    extends ConsumerState<QuotationComposerScreen> {
  late String _documentType;
  final _dateCtrl = TextEditingController(text: todayIsoDate());
  final _validUntilCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  bool _taxInclusive = false;
  bool _applyRoundOff = true;
  bool _loading = true;
  bool _saving = false;
  String? _error;

  List<Ledger> _ledgers = const [];
  List<Product> _products = const [];
  int? _selectedLedgerId;
  final List<_QuotationLine> _lines = [_QuotationLine()];

  @override
  void initState() {
    super.initState();
    _documentType = widget.documentType == 'proforma'
        ? 'proforma'
        : 'quotation';
    _loadData();
  }

  @override
  void dispose() {
    _dateCtrl.dispose();
    _validUntilCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final api = ref.read(apiClientProvider);
      final ledgersRaw =
          await api.get('/ledgers/', query: {'page': 1, 'page_size': 200})
              as Map<String, dynamic>;
      final productsRaw =
          await api.get('/products/', query: {'page': 1, 'page_size': 200})
              as Map<String, dynamic>;

      _ledgers = (ledgersRaw['items'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(Ledger.fromJson)
          .toList();
      _products = (productsRaw['items'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(Product.fromJson)
          .toList();

      if (widget.editQuotationId != null) {
        final raw =
            await api.get('/quotations/${widget.editQuotationId}')
                as Map<String, dynamic>;
        final q = Quotation.fromJson(raw);
        _documentType = q.documentType;
        _selectedLedgerId = q.ledgerId;
        _dateCtrl.text = q.quotationDate;
        _validUntilCtrl.text = q.validUntil ?? '';
        _notesCtrl.text = q.referenceNotes ?? '';
        _taxInclusive = q.taxInclusive;
        _applyRoundOff = q.applyRoundOff;
        _lines
          ..clear()
          ..addAll(
            q.items.map(
              (item) => _QuotationLine(
                product: _products
                    .where((p) => p.id == item.productId)
                    .firstOrNull,
                quantity: item.quantity,
                unitPrice: item.unitPrice,
              ),
            ),
          );
      } else if (_products.isNotEmpty) {
        _lines.first.product = _products.first;
        _lines.first.unitPrice = _products.first.price;
      }
      if (_selectedLedgerId == null && _ledgers.isNotEmpty) {
        _selectedLedgerId = _ledgers.first.id;
      }
    } catch (err) {
      _error = extractApiError(err, 'Unable to load quotation data');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  ({double taxable, double tax, double total}) _computeTotals() {
    double taxable = 0;
    double tax = 0;
    for (final line in _lines) {
      final p = line.product;
      if (p == null) continue;
      final grossOrNet = line.quantity * line.unitPrice;
      final rate = p.gstRate;
      if (_taxInclusive && rate > 0) {
        final base = grossOrNet / (1 + rate / 100);
        taxable += base;
        tax += grossOrNet - base;
      } else {
        taxable += grossOrNet;
        tax += grossOrNet * rate / 100;
      }
    }
    var total = taxable + tax;
    if (_applyRoundOff) {
      total = total.roundToDouble();
    }
    return (taxable: taxable, tax: tax, total: total);
  }

  Future<void> _submit() async {
    if (_selectedLedgerId == null) {
      setState(() => _error = 'Select a customer.');
      return;
    }
    final validLines = _lines
        .where((l) => l.product != null && l.quantity > 0)
        .toList();
    if (validLines.isEmpty) {
      setState(() => _error = 'Add at least one line item.');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final api = ref.read(apiClientProvider);
      final validUntil = _validUntilCtrl.text.trim();
      final payload = <String, dynamic>{
        if (widget.editQuotationId == null) 'document_type': _documentType,
        'ledger_id': _selectedLedgerId,
        'quotation_date': _dateCtrl.text.trim(),
        if (validUntil.isNotEmpty) 'valid_until': validUntil,
        'tax_inclusive': _taxInclusive,
        'apply_round_off': _applyRoundOff,
        if (_notesCtrl.text.trim().isNotEmpty)
          'reference_notes': _notesCtrl.text.trim(),
        'items': validLines
            .map(
              (l) => {
                'product_id': l.product!.id,
                'quantity': l.quantity,
                'unit_price': l.unitPrice,
              },
            )
            .toList(),
      };
      if (widget.editQuotationId != null) {
        await api.put('/quotations/${widget.editQuotationId}', data: payload);
      } else {
        await api.post('/quotations/', data: payload);
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              widget.editQuotationId != null
                  ? 'Updated'
                  : (_documentType == 'proforma'
                        ? 'Proforma invoice created'
                        : 'Quotation created'),
            ),
          ),
        );
        Navigator.of(context).pop(true);
      }
    } catch (err) {
      if (mounted) {
        setState(() => _error = extractApiError(err, 'Unable to save'));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final currency = ref.watch(authProvider).currencyCode;
    final totals = _computeTotals();

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.editQuotationId != null
              ? 'Edit ${_documentType == 'proforma' ? 'Proforma Invoice' : 'Quotation'}'
              : (_documentType == 'proforma'
                    ? 'New Proforma Invoice'
                    : 'New Quotation'),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'quotation', label: Text('Quotation')),
                    ButtonSegment(
                      value: 'proforma',
                      label: Text('Proforma Invoice'),
                    ),
                  ],
                  selected: {_documentType},
                  onSelectionChanged: widget.editQuotationId != null
                      ? null
                      : (s) => setState(() => _documentType = s.first),
                ),
                const SizedBox(height: 14),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        key: ValueKey(
                          'q-party-$_selectedLedgerId-${_ledgers.length}',
                        ),
                        isExpanded: true,
                        initialValue: _selectedLedgerId,
                        decoration: const InputDecoration(
                          labelText: 'Customer',
                        ),
                        items: _ledgers
                            .map(
                              (l) => DropdownMenuItem<int>(
                                value: l.id,
                                child: Text(
                                  l.name,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (v) =>
                            setState(() => _selectedLedgerId = v),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final created = await showQuickCreateLedgerDialog(
                            context,
                            ref.read(apiClientProvider),
                          );
                          if (created != null && mounted) {
                            setState(() {
                              _ledgers = [created, ..._ledgers];
                              _selectedLedgerId = created.id;
                            });
                          }
                        },
                        icon: const Icon(Icons.person_add_outlined, size: 18),
                        label: const Text('New'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _dateCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Date (YYYY-MM-DD)',
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _validUntilCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Valid until (opt)',
                          hintText: 'YYYY-MM-DD',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: SwitchListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Tax inclusive'),
                        value: _taxInclusive,
                        onChanged: (v) => setState(() => _taxInclusive = v),
                      ),
                    ),
                    Expanded(
                      child: SwitchListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Round off'),
                        value: _applyRoundOff,
                        onChanged: (v) => setState(() => _applyRoundOff = v),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    Text(
                      'Line Items',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Wrap(
                      spacing: 4,
                      children: [
                        TextButton.icon(
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            visualDensity: VisualDensity.compact,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          onPressed: () async {
                            final created = await showQuickCreateProductDialog(
                              context,
                              ref.read(apiClientProvider),
                            );
                            if (created != null && mounted) {
                              setState(() {
                                _products = [created, ..._products];
                                final empty = _lines
                                    .where((l) => l.product == null)
                                    .firstOrNull;
                                if (empty != null) {
                                  empty.product = created;
                                  empty.unitPrice = created.price;
                                } else {
                                  _lines.add(
                                    _QuotationLine(
                                      product: created,
                                      unitPrice: created.price,
                                    ),
                                  );
                                }
                              });
                            }
                          },
                          icon: const Icon(Icons.add_box_outlined, size: 17),
                          label: const Text('New product'),
                        ),
                        TextButton.icon(
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            visualDensity: VisualDensity.compact,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          onPressed: () => setState(
                            () => _lines.add(
                              _QuotationLine(
                                product: _products.firstOrNull,
                                unitPrice: _products.firstOrNull?.price ?? 0,
                              ),
                            ),
                          ),
                          icon: const Icon(Icons.add, size: 18),
                          label: const Text('Add line'),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ..._lines.asMap().entries.map((entry) {
                  final idx = entry.key;
                  final line = entry.value;
                  final gst = line.product?.gstRate ?? 18;
                  return Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: DropdownButtonFormField<int>(
                                  key: ValueKey(
                                    'q-prod-$idx-${line.product?.id}-${_products.length}',
                                  ),
                                  isExpanded: true,
                                  initialValue: line.product?.id,
                                  decoration: InputDecoration(
                                    labelText: 'Product ${idx + 1}',
                                  ),
                                  items: _products
                                      .map(
                                        (p) => DropdownMenuItem<int>(
                                          value: p.id,
                                          child: Text(
                                            p.name,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      )
                                      .toList(),
                                  onChanged: (pid) {
                                    final prod = _products
                                        .where((p) => p.id == pid)
                                        .firstOrNull;
                                    if (prod != null) {
                                      setState(() {
                                        line.product = prod;
                                        line.unitPrice = prod.price;
                                      });
                                    }
                                  },
                                ),
                              ),
                              IconButton(
                                tooltip: 'Quick add product',
                                onPressed: () async {
                                  final created =
                                      await showQuickCreateProductDialog(
                                        context,
                                        ref.read(apiClientProvider),
                                      );
                                  if (created != null && mounted) {
                                    setState(() {
                                      _products = [created, ..._products];
                                      line.product = created;
                                      line.unitPrice = created.price;
                                    });
                                  }
                                },
                                icon: const Icon(Icons.add_circle_outline),
                              ),
                              if (_lines.length > 1)
                                IconButton(
                                  onPressed: () =>
                                      setState(() => _lines.removeAt(idx)),
                                  icon: const Icon(Icons.delete_outline),
                                ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: TextFormField(
                                  initialValue: line.quantity.toString(),
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                  decoration: const InputDecoration(
                                    labelText: 'Qty',
                                  ),
                                  onChanged: (v) => setState(
                                    () => line.quantity =
                                        double.tryParse(v) ?? 0,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                flex: 2,
                                child: TextFormField(
                                  key: ValueKey('q-rate-${line.product?.id}'),
                                  initialValue: line.unitPrice.toStringAsFixed(
                                    2,
                                  ),
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                  decoration: const InputDecoration(
                                    labelText: 'Rate',
                                  ),
                                  onChanged: (v) => setState(
                                    () => line.unitPrice =
                                        double.tryParse(v) ?? 0,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Chip(
                                label: Text(
                                  'GST ${gst % 1 == 0 ? gst.toInt() : gst}%',
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                }),
                TextField(
                  controller: _notesCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Reference notes (optional)',
                  ),
                ),
                const SizedBox(height: 14),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Taxable'),
                            Text(formatMoney(totals.taxable, currency)),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('GST'),
                            Text(formatMoney(totals.tax, currency)),
                          ],
                        ),
                        const Divider(height: 16),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Estimated Total',
                              style: TextStyle(fontWeight: FontWeight.w800),
                            ),
                            Text(
                              formatMoney(totals.total, currency),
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
                if (_error != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _saving ? null : _submit,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                  ),
                  child: Text(
                    _saving
                        ? 'Saving...'
                        : (widget.editQuotationId != null
                              ? 'Update'
                              : (_documentType == 'proforma'
                                    ? 'Create Proforma Invoice'
                                    : 'Create Quotation')),
                  ),
                ),
                const SizedBox(height: 24),
              ],
            ),
    );
  }
}
