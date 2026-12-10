import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api_client.dart';
import '../../core/formatters.dart';
import '../../models/models.dart';
import '../../providers/app_providers.dart';
import '../../widgets/common.dart';

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  int? _selectedFyId;

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final fyAsync = ref.watch(financialYearsProvider);
    final metricsAsync = ref.watch(dashboardProvider(_selectedFyId));
    final currency = auth.currencyCode;

    return Scaffold(
      appBar: AppBar(
        title: const CompanySwitcherButton(),
        actions: [
          fyAsync.whenOrNull(
                data: (years) {
                  if (years.isEmpty) return const SizedBox.shrink();
                  final active = years.where((y) => y.isActive).firstOrNull;
                  final currentId = _selectedFyId ?? active?.id;
                  return PopupMenuButton<int>(
                    tooltip: 'Financial Year',
                    initialValue: currentId,
                    onSelected: (id) async {
                      setState(() => _selectedFyId = id);
                      try {
                        await ref
                            .read(apiClientProvider)
                            .put('/financial-years/$id/activate');
                        ref.invalidate(financialYearsProvider);
                        ref.invalidate(dashboardProvider(_selectedFyId));
                      } catch (_) {}
                    },
                    itemBuilder: (_) => years
                        .map(
                          (y) => PopupMenuItem<int>(
                            value: y.id,
                            child: Text(
                              y.isActive ? '${y.label} (Active)' : y.label,
                            ),
                          ),
                        )
                        .toList(),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Chip(
                        avatar: const Icon(
                          Icons.calendar_today_outlined,
                          size: 14,
                        ),
                        label: Text(
                          years
                                  .where((y) => y.id == currentId)
                                  .firstOrNull
                                  ?.label ??
                              'FY',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    ),
                  );
                },
              ) ??
              const SizedBox.shrink(),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(financialYearsProvider);
          ref.invalidate(dashboardProvider(_selectedFyId));
          await ref.read(dashboardProvider(_selectedFyId).future);
        },
        child: metricsAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (err, _) => ErrorStateView(
            message: extractApiError(err, 'Unable to load dashboard'),
            onRetry: () => ref.invalidate(dashboardProvider(_selectedFyId)),
          ),
          data: (m) => _DashboardBody(metrics: m, currency: currency),
        ),
      ),
    );
  }
}

class _DashboardBody extends StatelessWidget {
  const _DashboardBody({required this.metrics, required this.currency});

  final DashboardMetrics metrics;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              FilledButton.icon(
                onPressed: () => context.push('/invoices/new?type=sales'),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('New invoice'),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: () => context.push('/payments'),
                icon: const Icon(Icons.payments_outlined, size: 18),
                label: const Text('Payments'),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: () => context.push('/reports'),
                icon: const Icon(Icons.bar_chart_outlined, size: 18),
                label: const Text('Reports'),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: () => context.push('/invoices/new?type=purchase'),
                icon: const Icon(Icons.shopping_bag_outlined, size: 18),
                label: const Text('Purchase bill'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, constraints) {
            final cols = constraints.maxWidth >= 900
                ? 4
                : (constraints.maxWidth >= 600 ? 3 : 2);
            final ratio = cols >= 4 ? 1.55 : (cols == 3 ? 1.48 : 1.45);
            return GridView.count(
              crossAxisCount: cols,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              childAspectRatio: ratio,
              children: [
            MetricCard(
              title: 'Total Sales',
              value: formatMoney(metrics.totalSales, currency),
              subtitle:
                  '${metrics.salesInvoiceCount} bills · This mo ${formatMoney(metrics.thisMonthSales, currency)}',
              icon: Icons.trending_up,
            ),
            MetricCard(
              title: 'Receivables Due',
              value: formatMoney(metrics.outstandingAmount, currency),
              subtitle:
                  '${metrics.unpaidCount} unpaid · Overdue ${formatMoney(metrics.overdueAmount, currency)}',
              icon: Icons.account_balance_wallet_outlined,
              accent: const Color(0xFFB45309),
            ),
            MetricCard(
              title: 'Received',
              value: formatMoney(metrics.receivedTotal, currency),
              subtitle:
                  'This mo ${formatMoney(metrics.thisMonthReceived, currency)}',
              icon: Icons.check_circle_outline,
              accent: const Color(0xFF0F766E),
            ),
            MetricCard(
              title: 'Purchases & Stock',
              value: formatMoney(metrics.totalPurchases, currency),
              subtitle:
                  '${metrics.totalProducts} items · ${metrics.lowStockCount} low stock',
              icon: Icons.inventory_2_outlined,
            ),
              ],
            );
          },
        ),
        if (metrics.monthly.isNotEmpty) ...[
          const SizedBox(height: 20),
          Text(
            'Monthly Activity',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                children: metrics.monthly.reversed.take(6).map((pt) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 68,
                          child: Text(
                            pt.label,
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Sales: ${formatMoney(pt.sales, currency)}',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                'Receipts: ${formatMoney(pt.receipts, currency)} · Purchases: ${formatMoney(pt.purchases, currency)}',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
        ],
        if (metrics.topProducts.isNotEmpty) ...[
          const SizedBox(height: 20),
          Text(
            'Top Products',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: metrics.topProducts.take(5).map((p) {
                return ListTile(
                  title: Text(
                    p.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text('${formatQty(p.quantity)} units sold'),
                  trailing: Text(
                    formatMoney(p.revenue, currency),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
        const SizedBox(height: 24),
      ],
    );
  }
}
