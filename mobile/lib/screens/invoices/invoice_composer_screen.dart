import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_client.dart';
import '../../core/formatters.dart';
import '../../models/models.dart';
import '../../providers/app_providers.dart';
import '../../widgets/quick_create_dialogs.dart';

const List<double> kInvoiceGstSlabs = [0, 0.25, 3, 5, 12, 18, 28, 40];
const double kDefaultInvoiceGstRate = 18;

class _ComposerLine {
  _ComposerLine({
    this.product,
    this.quantity = 1,
    this.unitPrice = 0,
    this.gstRate = kDefaultInvoiceGstRate,
    this.description = '',
  });

  Product? product;
  double quantity;
  double unitPrice;
  double gstRate;
  String description;
}

class InvoiceComposerScreen extends ConsumerStatefulWidget {
  const InvoiceComposerScreen({
    super.key,
    this.voucherType = 'sales',
    this.editInvoiceId,
  });

  final String voucherType;
  final int? editInvoiceId;

  @override
  ConsumerState<InvoiceComposerScreen> createState() =>
      _InvoiceComposerScreenState();
}

class _InvoiceComposerScreenState extends ConsumerState<InvoiceComposerScreen> {
  late String _voucherType;
  final _invoiceDateCtrl = TextEditingController(text: todayIsoDate());
  final _notesCtrl = TextEditingController();
  bool _taxInclusive = false;
  bool _applyRoundOff = true;
  bool _loading = true;
  bool _saving = false;
  String? _error;

  List<Ledger> _ledgers = const [];
  List<Product> _products = const [];
  int? _selectedLedgerId;
  final List<_ComposerLine> _lines = [_ComposerLine()];

  @override
  void initState() {
    super.initState();
    _voucherType = widget.voucherType;
    _loadData();
  }

  @override
  void dispose() {
    _invoiceDateCtrl.dispose();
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

      if (widget.editInvoiceId != null) {
        final invRaw =
            await api.get('/invoices/${widget.editInvoiceId}')
                as Map<String, dynamic>;
        final inv = Invoice.fromJson(invRaw);
        _voucherType = inv.voucherType;
        _selectedLedgerId = inv.ledgerId;
        _invoiceDateCtrl.text = inv.invoiceDate;
        _notesCtrl.text = inv.referenceNotes ?? '';
        _taxInclusive = inv.taxInclusive;
        _applyRoundOff = inv.applyRoundOff;
        _lines
          ..clear()
          ..addAll(
            inv.items.map(
              (item) => _ComposerLine(
                product: _products
                    .where((p) => p.id == item.productId)
                    .firstOrNull,
                quantity: item.quantity,
                unitPrice: item.unitPrice,
                gstRate: item.gstRate,
                description: item.description ?? '',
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
      _error = extractApiError(err, 'Unable to load composer data');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  bool get _isCompositionSale {
    final comp = ref.read(authProvider).activeCompany;
    return _voucherType == 'sales' && (comp?.isCompositionDealer ?? false);
  }

  ({double taxable, double tax, double total}) _computeTotals() {
    double taxable = 0;
    double tax = 0;
    for (final line in _lines) {
      if (line.product == null) continue;
      final grossOrNet = line.quantity * line.unitPrice;
      final rate = _isCompositionSale ? 0.0 : line.gstRate;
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
      setState(() => _error = 'Select a customer or supplier.');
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
      final payload = {
        'voucher_type': _voucherType,
        'ledger_id': _selectedLedgerId,
        'invoice_date': _invoiceDateCtrl.text.trim(),
        'tax_inclusive': _taxInclusive,
        'apply_round_off': _applyRoundOff,
        'reference_notes': _notesCtrl.text.trim(),
        'items': validLines
            .map(
              (l) => {
                'product_id': l.product!.id,
                'quantity': l.quantity,
                'unit_price': l.unitPrice,
                'gst_rate': _isCompositionSale ? 0 : l.gstRate,
                if (l.description.trim().isNotEmpty)
                  'description': l.description.trim(),
              },
            )
            .toList(),
      };
      if (widget.editInvoiceId != null) {
        await api.put('/invoices/${widget.editInvoiceId}', data: payload);
      } else {
        await api.post('/invoices/', data: payload);
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              widget.editInvoiceId != null ? 'Bill updated' : 'Bill created',
            ),
          ),
        );
        Navigator.of(context).pop();
      }
    } catch (err) {
      if (mounted) {
        setState(() => _error = extractApiError(err, 'Unable to save bill'));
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
          widget.editInvoiceId != null
              ? 'Edit Bill'
              : (_isCompositionSale ? 'New Bill of Supply' : 'New Invoice'),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'sales', label: Text('Sales')),
                    ButtonSegment(value: 'purchase', label: Text('Purchase')),
                  ],
                  selected: {_voucherType},
                  onSelectionChanged: widget.editInvoiceId != null
                      ? null
                      : (s) => setState(() => _voucherType = s.first),
                ),
                const SizedBox(height: 14),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        key: ValueKey('party-$_selectedLedgerId-${_ledgers.length}'),
                        isExpanded: true,
                        initialValue: _selectedLedgerId,
                        decoration: InputDecoration(
                          labelText: _voucherType == 'purchase'
                              ? 'Supplier'
                              : 'Customer / Party',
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
                            initialPartyType: _voucherType == 'purchase'
                                ? 'supplier'
                                : 'customer',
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
                TextField(
                  controller: _invoiceDateCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Date (YYYY-MM-DD)',
                  ),
                ),
                const SizedBox(height: 12),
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
                                final emptyLine = _lines
                                    .where((l) => l.product == null)
                                    .firstOrNull;
                                if (emptyLine != null) {
                                  emptyLine.product = created;
                                  emptyLine.unitPrice = created.price;
                                  emptyLine.gstRate = kDefaultInvoiceGstRate;
                                } else {
                                  _lines.add(
                                    _ComposerLine(
                                      product: created,
                                      unitPrice: created.price,
                                      gstRate: kDefaultInvoiceGstRate,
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
                          onPressed: () {
                            setState(() {
                              _lines.add(
                                _ComposerLine(
                                  product: _products.firstOrNull,
                                  unitPrice: _products.firstOrNull?.price ?? 0,
                                  gstRate: kDefaultInvoiceGstRate,
                                ),
                              );
                            });
                          },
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
                  final slabs = kInvoiceGstSlabs.contains(line.gstRate)
                      ? kInvoiceGstSlabs
                      : ([...kInvoiceGstSlabs, line.gstRate]..sort());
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
                                  key: ValueKey('prod-$idx-${line.product?.id}-${_products.length}'),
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
                                      line.gstRate = kDefaultInvoiceGstRate;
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
                                  key: ValueKey('rate-${line.product?.id}'),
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
                              Expanded(
                                flex: 2,
                                child: DropdownButtonFormField<double>(
                                  isExpanded: true,
                                  initialValue: _isCompositionSale
                                      ? 0
                                      : line.gstRate,
                                  decoration: const InputDecoration(
                                    labelText: 'GST %',
                                  ),
                                  items:
                                      (_isCompositionSale ? const [0.0] : slabs)
                                          .map(
                                            (r) => DropdownMenuItem<double>(
                                              value: r,
                                              child: Text(
                                                '${r % 1 == 0 ? r.toInt() : r}%',
                                              ),
                                            ),
                                          )
                                          .toList(),
                                  onChanged: _isCompositionSale
                                      ? null
                                      : (v) => setState(
                                          () => line.gstRate =
                                              v ?? kDefaultInvoiceGstRate,
                                        ),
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
                  color: Theme.of(context).colorScheme.primaryContainer.withValues(
                    alpha: 0.45,
                  ),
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
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 16,
                                color: Theme.of(context).colorScheme.primary,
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
                        : (widget.editInvoiceId != null
                              ? 'Update Bill'
                              : 'Create Bill'),
                  ),
                ),
                const SizedBox(height: 24),
              ],
            ),
    );
  }
}
