import 'package:flutter/material.dart';

import '../core/api_client.dart';
import '../models/models.dart';

/// Quick modal to create a Customer or Supplier directly inside Invoice / Quotation composers.
Future<Ledger?> showQuickCreateLedgerDialog(
  BuildContext context,
  ApiClient api, {
  String initialPartyType = 'customer',
}) async {
  final nameCtrl = TextEditingController();
  final phoneCtrl = TextEditingController();
  final gstCtrl = TextEditingController();
  final addrCtrl = TextEditingController();
  final emailCtrl = TextEditingController();
  String partyType = initialPartyType;
  bool saving = false;
  String? error;

  return showModalBottomSheet<Ledger>(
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
                'Add Customer / Party',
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
                onSelectionChanged: saving
                    ? null
                    : (s) => setModalState(() => partyType = s.first),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: nameCtrl,
                autofocus: true,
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
                decoration: const InputDecoration(
                  labelText: 'GSTIN (optional)',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: emailCtrl,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Email (optional)',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: addrCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Address (optional)',
                ),
              ),
              if (error != null) ...[
                const SizedBox(height: 10),
                Text(
                  error!,
                  style: TextStyle(color: Theme.of(ctx).colorScheme.error),
                ),
              ],
              const SizedBox(height: 16),
              FilledButton(
                onPressed: saving
                    ? null
                    : () async {
                        if (nameCtrl.text.trim().isEmpty) {
                          setModalState(() => error = 'Enter a party name.');
                          return;
                        }
                        setModalState(() {
                          saving = true;
                          error = null;
                        });
                        try {
                          final raw = await api.post(
                            '/ledgers/',
                            data: {
                              'name': nameCtrl.text.trim(),
                              'address': addrCtrl.text.trim(),
                              'gst': gstCtrl.text.trim().toUpperCase(),
                              'pan': '',
                              'party_type': partyType,
                              'opening_balance': 0,
                              'phone_number': phoneCtrl.text.trim(),
                              'email': emailCtrl.text.trim(),
                              'website': '',
                              'bank_name': '',
                              'branch_name': '',
                              'account_name': '',
                              'account_number': '',
                              'ifsc_code': '',
                            },
                          );
                          final created = Ledger.fromJson(
                            raw as Map<String, dynamic>,
                          );
                          if (ctx.mounted) Navigator.of(ctx).pop(created);
                        } catch (err) {
                          setModalState(() {
                            saving = false;
                            error = extractApiError(
                              err,
                              'Unable to create party',
                            );
                          });
                        }
                      },
                child: Text(saving ? 'Saving...' : 'Add Party'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Quick modal to create a Product directly inside Invoice / Quotation composers.
Future<Product?> showQuickCreateProductDialog(
  BuildContext context,
  ApiClient api,
) async {
  final nameCtrl = TextEditingController();
  final skuCtrl = TextEditingController(
    text: 'SKU-${DateTime.now().millisecondsSinceEpoch % 100000}',
  );
  final hsnCtrl = TextEditingController();
  final priceCtrl = TextEditingController();
  final unitCtrl = TextEditingController(text: 'pcs');
  double gstRate = 18;
  bool trackInv = true;
  bool saving = false;
  String? error;

  const gstSlabs = <double>[0, 0.25, 3, 5, 12, 18, 28, 40];

  return showModalBottomSheet<Product>(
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
                'Add Product / Service',
                style: Theme.of(
                  ctx,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: nameCtrl,
                autofocus: true,
                decoration: const InputDecoration(labelText: 'Product name *'),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: skuCtrl,
                      decoration: const InputDecoration(labelText: 'SKU *'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: hsnCtrl,
                      decoration: const InputDecoration(labelText: 'HSN / SAC'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: TextField(
                      controller: priceCtrl,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Selling price *',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 2,
                    child: DropdownButtonFormField<double>(
                      isExpanded: true,
                      initialValue: gstRate,
                      decoration: const InputDecoration(labelText: 'GST %'),
                      items: gstSlabs
                          .map(
                            (r) => DropdownMenuItem<double>(
                              value: r,
                              child: Text('${r % 1 == 0 ? r.toInt() : r}%'),
                            ),
                          )
                          .toList(),
                      onChanged: saving
                          ? null
                          : (v) => setModalState(() => gstRate = v ?? 18),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: unitCtrl,
                      decoration: const InputDecoration(labelText: 'Unit'),
                    ),
                  ),
                ],
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Track inventory'),
                value: trackInv,
                onChanged: saving
                    ? null
                    : (v) => setModalState(() => trackInv = v),
              ),
              if (error != null) ...[
                const SizedBox(height: 6),
                Text(
                  error!,
                  style: TextStyle(color: Theme.of(ctx).colorScheme.error),
                ),
              ],
              const SizedBox(height: 12),
              FilledButton(
                onPressed: saving
                    ? null
                    : () async {
                        if (nameCtrl.text.trim().isEmpty ||
                            skuCtrl.text.trim().isEmpty) {
                          setModalState(
                            () => error = 'Enter product name and SKU.',
                          );
                          return;
                        }
                        final price = double.tryParse(priceCtrl.text.trim());
                        if (price == null || price < 0) {
                          setModalState(
                            () => error = 'Enter a valid selling price.',
                          );
                          return;
                        }
                        setModalState(() {
                          saving = true;
                          error = null;
                        });
                        try {
                          final raw = await api.post(
                            '/products/',
                            data: {
                              'sku': skuCtrl.text.trim(),
                              'name': nameCtrl.text.trim(),
                              'description': '',
                              'hsn_sac': hsnCtrl.text.trim(),
                              'price': price,
                              'gst_rate': gstRate,
                              'unit': unitCtrl.text.trim().isEmpty
                                  ? 'pcs'
                                  : unitCtrl.text.trim(),
                              'allow_decimal': false,
                              'maintain_inventory': trackInv,
                              'is_producable': false,
                            },
                          );
                          final created = Product.fromJson(
                            raw as Map<String, dynamic>,
                          );
                          if (ctx.mounted) Navigator.of(ctx).pop(created);
                        } catch (err) {
                          setModalState(() {
                            saving = false;
                            error = extractApiError(
                              err,
                              'Unable to create product',
                            );
                          });
                        }
                      },
                child: Text(saving ? 'Saving...' : 'Add Product'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
