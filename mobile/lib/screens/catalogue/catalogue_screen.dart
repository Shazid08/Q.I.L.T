import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_client.dart';
import '../../core/formatters.dart';
import '../../models/models.dart';
import '../../providers/app_providers.dart';
import '../../widgets/common.dart';

class CatalogueScreen extends ConsumerStatefulWidget {
  const CatalogueScreen({super.key});

  @override
  ConsumerState<CatalogueScreen> createState() => _CatalogueScreenState();
}

class _CatalogueScreenState extends ConsumerState<CatalogueScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const CompanySwitcherButton(),
        bottom: TabBar(
          controller: _tabs,
          tabs: const [
            Tab(text: 'Products'),
            Tab(text: 'Inventory'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabs,
        children: const [_ProductsTab(), _InventoryTab()],
      ),
    );
  }
}

class _ProductsTab extends ConsumerStatefulWidget {
  const _ProductsTab();

  @override
  ConsumerState<_ProductsTab> createState() => _ProductsTabState();
}

class _ProductsTabState extends ConsumerState<_ProductsTab> {
  final _searchCtrl = TextEditingController();
  bool _loading = true;
  String? _error;
  List<Product> _items = const [];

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
                    '/products/',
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
          .map(Product.fromJson)
          .toList();
      if (mounted) setState(() => _items = list);
    } catch (err) {
      if (mounted) {
        setState(
          () => _error = extractApiError(err, 'Unable to load products'),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openProductEditor([Product? existing]) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final skuCtrl = TextEditingController(
      text:
          existing?.sku ??
          'SKU-${DateTime.now().millisecondsSinceEpoch % 100000}',
    );
    final hsnCtrl = TextEditingController(text: existing?.hsnSac ?? '');
    final priceCtrl = TextEditingController(
      text: existing != null ? existing.price.toStringAsFixed(2) : '',
    );
    final gstCtrl = TextEditingController(
      text: (existing?.gstRate ?? 18).toString(),
    );
    final unitCtrl = TextEditingController(text: existing?.unit ?? 'pcs');
    bool trackInv = existing?.maintainInventory ?? true;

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
                  existing == null ? 'Add Product' : 'Edit Product',
                  style: Theme.of(
                    ctx,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Product name *',
                  ),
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
                        decoration: const InputDecoration(labelText: 'HSN/SAC'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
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
                      child: TextField(
                        controller: gstCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(labelText: 'GST %'),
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
                  onChanged: (v) => setModalState(() => trackInv = v),
                ),
                const SizedBox(height: 12),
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
        'sku': skuCtrl.text.trim(),
        'name': nameCtrl.text.trim(),
        'description': existing?.description ?? '',
        'hsn_sac': hsnCtrl.text.trim(),
        'price': double.tryParse(priceCtrl.text.trim()) ?? 0,
        'gst_rate': double.tryParse(gstCtrl.text.trim()) ?? 18,
        'unit': unitCtrl.text.trim().isEmpty ? 'pcs' : unitCtrl.text.trim(),
        'allow_decimal': existing?.allowDecimal ?? false,
        'maintain_inventory': trackInv,
        'is_producable': existing?.isProducable ?? false,
      };
      if (existing == null) {
        await api.post('/products/', data: body);
      } else {
        await api.put('/products/${existing.id}', data: body);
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

  @override
  Widget build(BuildContext context) {
    final currency = ref.watch(authProvider).currencyCode;
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openProductEditor(),
        icon: const Icon(Icons.add),
        label: const Text('Add Product'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
            child: TextField(
              controller: _searchCtrl,
              decoration: const InputDecoration(
                hintText: 'Search product, SKU, or HSN...',
                prefixIcon: Icon(Icons.search),
              ),
              onSubmitted: (_) => _load(),
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                ? ErrorStateView(message: _error!, onRetry: _load)
                : _items.isEmpty
                ? EmptyStateCard(
                    title: 'No products',
                    message: 'Add products to bill faster.',
                    action: FilledButton(
                      onPressed: () => _openProductEditor(),
                      child: const Text('Add Product'),
                    ),
                  )
                : RefreshIndicator(
                    onRefresh: _load,
                    child: ListView.separated(
                      padding: const EdgeInsets.fromLTRB(12, 6, 12, 88),
                      itemCount: _items.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (_, i) {
                        final p = _items[i];
                        return Card(
                          child: ListTile(
                            onTap: () => _openProductEditor(p),
                            title: Text(
                              p.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            subtitle: Text(
                              'SKU: ${p.sku} · GST ${p.gstRate.toStringAsFixed(p.gstRate % 1 == 0 ? 0 : 1)}% · ${p.unit}',
                            ),
                            trailing: Text(
                              formatMoney(p.price, currency),
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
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

class _InventoryTab extends ConsumerStatefulWidget {
  const _InventoryTab();

  @override
  ConsumerState<_InventoryTab> createState() => _InventoryTabState();
}

class _InventoryTabState extends ConsumerState<_InventoryTab> {
  bool _loading = true;
  String? _error;
  List<InventoryRow> _rows = const [];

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
                  .get('/inventory/', query: {'page': 1, 'page_size': 100})
              as Map<String, dynamic>;
      final list = (raw['items'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(InventoryRow.fromJson)
          .toList();
      if (mounted) setState(() => _rows = list);
    } catch (err) {
      if (mounted) {
        setState(
          () => _error = extractApiError(err, 'Unable to load inventory'),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _adjustStock(InventoryRow row) async {
    final qtyCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Adjust ${row.productName}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Current stock: ${formatQty(row.quantity)} ${row.unit}'),
            const SizedBox(height: 12),
            TextField(
              controller: qtyCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
                signed: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Quantity delta (+ or -)',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: noteCtrl,
              decoration: const InputDecoration(labelText: 'Note (optional)'),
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
            child: const Text('Apply'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final delta = double.tryParse(qtyCtrl.text.trim()) ?? 0;
    if (delta == 0) return;

    try {
      await ref
          .read(apiClientProvider)
          .post(
            '/inventory/adjust',
            data: {
              'product_id': row.productId,
              'quantity': delta,
              if (noteCtrl.text.trim().isNotEmpty)
                'note': noteCtrl.text.trim(),
            },
          );
      await _load();
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(extractApiError(err, 'Adjustment failed'))),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) return ErrorStateView(message: _error!, onRetry: _load);
    if (_rows.isEmpty) {
      return const EmptyStateCard(
        title: 'No inventory tracked',
        message: 'Inventory-tracked products will show stock levels here.',
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.all(12),
        itemCount: _rows.length,
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (_, i) {
          final r = _rows[i];
          final low = r.reorderLevel != null && r.quantity <= r.reorderLevel!;
          return Card(
            child: ListTile(
              onTap: () => _adjustStock(r),
              title: Text(
                r.productName,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text('SKU: ${r.sku}'),
              trailing: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${formatQty(r.quantity)} ${r.unit}',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: low ? Theme.of(context).colorScheme.error : null,
                    ),
                  ),
                  if (low)
                    Text(
                      'Low stock',
                      style: TextStyle(
                        fontSize: 11,
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
