import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_filter.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/responsive.dart';
import '../../../domain/entities/dashboard_summary.dart';
import '../../providers/auth_provider.dart';
import '../../providers/fleet_providers.dart';
import '../../widgets/icon_badge.dart';
import '../../widgets/summary_card.dart';
import '../../widgets/sync_badge.dart';
import '../invoices/invoice_detail_screen.dart';
import '../invoices/invoice_form_screen.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  Future<void> _selectPreset(
    BuildContext context,
    WidgetRef ref,
    DashboardFilterPreset preset,
  ) async {
    if (preset == DashboardFilterPreset.custom) {
      final current = ref.read(dashboardFilterProvider);
      final picked = await showDateRangePicker(
        context: context,
        firstDate: DateTime(2020),
        lastDate: DateTime.now().add(const Duration(days: 365)),
        initialDateRange: DateTimeRange(start: current.start, end: current.end),
      );
      if (picked != null) {
        ref.read(dashboardFilterProvider.notifier).state =
            DateRangeFilter.fromPreset(
          DashboardFilterPreset.custom,
          customStart: picked.start,
          customEnd: picked.end,
        );
      }
      return;
    }
    ref.read(dashboardFilterProvider.notifier).state =
        DateRangeFilter.fromPreset(preset);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider).user;
    final filter = ref.watch(dashboardFilterProvider);
    final summaryAsync = ref.watch(dashboardSummaryProvider);
    final syncStatusAsync = ref.watch(syncStatusProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('QuickBill Dashboard'),
            if (user != null)
              Text(
                user.companyName?.isNotEmpty == true
                    ? user.companyName!
                    : user.fullName,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
          ],
        ),
        actions: [
          syncStatusAsync.when(
            data: (s) => IconButton(
              tooltip: s.pendingCount == 0
                  ? 'All synced'
                  : '${s.pendingCount} pending sync',
              onPressed: () =>
                  ref.read(manualSyncControllerProvider.notifier).syncNow(),
              icon: Badge(
                isLabelVisible: s.pendingCount > 0,
                label: Text('${s.pendingCount}'),
                child: const Icon(Icons.cloud_sync_outlined),
              ),
            ),
            loading: () => const SizedBox.shrink(),
            error: (_, _) => const SizedBox.shrink(),
          ),
          IconButton(
            tooltip: 'New Invoice',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const InvoiceFormScreen()),
            ),
            icon: const Icon(Icons.add_circle_outline),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(dashboardSummaryProvider);
          await ref.read(manualSyncControllerProvider.notifier).syncNow();
        },
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: context.contentMaxWidth),
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                context.horizontalPadding,
                8,
                context.horizontalPadding,
                24 + context.safePadding.bottom,
              ),
          children: [
            // Date Filter Chips
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: DashboardFilterPreset.values.map((preset) {
                  final selected = filter.preset == preset;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(preset.label),
                      selected: selected,
                      onSelected: (_) => _selectPreset(context, ref, preset),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Period: ${Formatters.date(filter.start)} – ${Formatters.date(filter.end)}',
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 14),

            summaryAsync.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(40),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (err, _) => Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text('Error loading dashboard: $err'),
                ),
              ),
              data: (summary) => _DashboardBody(summary: summary),
            ),
          ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DashboardBody extends StatelessWidget {
  final DashboardSummary summary;
  const _DashboardBody({required this.summary});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isProfitPositive = summary.netProfit >= 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Hero Net Profit Banner
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: isProfitPositive
                  ? [const Color(0xFF0F4C81), const Color(0xFF0E9F6E)]
                  : [const Color(0xFF7F1D1D), const Color(0xFFDC2626)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Net Profit (Selected Period)',
                style: TextStyle(color: Colors.white70, fontSize: 13),
              ),
              const SizedBox(height: 6),
              Text(
                Formatters.currency(summary.netProfit),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _HeroMetric(
                      label: 'Completed Revenue',
                      value: Formatters.currency(summary.totalRevenue),
                    ),
                  ),
                  Expanded(
                    child: _HeroMetric(
                      label: 'Total Expenses',
                      value: Formatters.currency(summary.totalExpenses),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // KPI Grid (6 metrics) using MediaQuery screen width
        Builder(
          builder: (context) {
            final crossCount = context.gridColumns(compact: 2, medium: 3, expanded: 3);
            final aspectRatio = context.isCompact ? 1.15 : 1.45;
            return GridView.count(
              crossAxisCount: crossCount,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: aspectRatio,
              children: [
                SummaryCard(
                  title: 'Monthly Revenue',
                  value: Formatters.compactCurrency(summary.totalRevenue),
                  subtitle: 'Completed invoices',
                  icon: Icons.trending_up_rounded,
                  color: AppColors.profit,
                ),
                SummaryCard(
                  title: 'Total Expenses',
                  value: Formatters.compactCurrency(summary.totalExpenses),
                  subtitle: 'All fleet costs',
                  icon: Icons.receipt_long_rounded,
                  color: AppColors.expense,
                ),
                SummaryCard(
                  title: 'Pending Payments',
                  value: Formatters.compactCurrency(summary.pendingPaymentsAmount),
                  subtitle: '${summary.pendingPaymentsCount} unpaid invoice(s)',
                  icon: Icons.pending_actions_rounded,
                  color: AppColors.warning,
                ),
                SummaryCard(
                  title: 'Total Invoices',
                  value: '${summary.totalInvoices}',
                  subtitle: 'In selected period',
                  icon: Icons.description_rounded,
                  color: AppColors.info,
                ),
                SummaryCard(
                  title: 'Total Vehicles',
                  value: '${summary.totalVehicles}',
                  subtitle: 'Registered fleet',
                  icon: Icons.local_shipping_rounded,
                  color: AppColors.primary,
                ),
                SummaryCard(
                  title: 'Net Margin',
                  value: summary.totalRevenue > 0
                      ? '${((summary.netProfit / summary.totalRevenue) * 100).toStringAsFixed(1)}%'
                      : '0.0%',
                  subtitle: 'Profitability ratio',
                  icon: Icons.pie_chart_rounded,
                  color: AppColors.secondary,
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 18),

        // Monthly Earnings & Expense Charts
        Text(
          'Monthly Earnings vs Expenses',
          style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: summary.monthlySeries.isEmpty
                ? const Padding(
                    padding: EdgeInsets.symmetric(vertical: 28),
                    child: Center(
                      child: Text(
                        'Create invoices and expenses to visualize monthly charts.',
                      ),
                    ),
                  )
                : Column(
                    children: [
                      SizedBox(
                        height: context.hp(0.26, min: 190, max: 280),
                        child: _MonthlyBarChart(points: summary.monthlySeries),
                      ),
                      const SizedBox(height: 10),
                      const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          _LegendDot(color: AppColors.profit, label: 'Earnings'),
                          SizedBox(width: 20),
                          _LegendDot(color: AppColors.expense, label: 'Expenses'),
                        ],
                      ),
                    ],
                  ),
          ),
        ),
        const SizedBox(height: 18),

        // Vehicle-wise Earnings
        Text(
          'Vehicle-wise Earnings & Net Profit',
          style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        if (summary.vehicleEarnings.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text('No vehicles recorded yet.'),
            ),
          )
        else
          Card(
            child: Column(
              children: summary.vehicleEarnings.map((v) {
                return ListTile(
                  leading: const IconBadge(
                    icon: Icons.directions_car_rounded,
                    color: AppColors.primary,
                  ),
                  title: Text(
                    '${v.vehicleNumber} • ${v.vehicleName}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    'Rev: ${Formatters.compactCurrency(v.revenue)}  |  Exp: ${Formatters.compactCurrency(v.expenses)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: Text(
                    Formatters.currency(v.netProfit),
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: v.netProfit >= 0 ? AppColors.profit : AppColors.expense,
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        const SizedBox(height: 18),

        // Recent Invoices
        Text(
          'Recent Invoices',
          style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        if (summary.recentInvoices.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text('No invoices yet. Tap + to create your first invoice.'),
            ),
          )
        else
          Card(
            child: Column(
              children: summary.recentInvoices.map((inv) {
                return ListTile(
                  leading: IconBadge(
                    icon: Icons.receipt_long_rounded,
                    color: inv.paymentStatus == 'Completed'
                        ? AppColors.profit
                        : AppColors.warning,
                  ),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => InvoiceDetailScreen(invoice: inv),
                    ),
                  ),
                  title: Text(
                    '${inv.invoiceNumber} • ${inv.customerName}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    '${inv.vehicleNumber} • ${Formatters.date(inv.invoiceDate)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        Formatters.currency(inv.totalAmount),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 2),
                      SyncBadge(state: inv.syncStatus),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
      ],
    );
  }
}

class _HeroMetric extends StatelessWidget {
  final String label;
  final String value;
  const _HeroMetric({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: Colors.white70, fontSize: 11)),
        const SizedBox(height: 2),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;
  const _LegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(label, style: const TextStyle(fontSize: 12)),
      ],
    );
  }
}

class _MonthlyBarChart extends StatelessWidget {
  final List<MonthlyFinancialPoint> points;
  const _MonthlyBarChart({required this.points});

  @override
  Widget build(BuildContext context) {
    final maxVal = points.fold<double>(
      1000,
      (prev, e) => [prev, e.revenue, e.expenses].reduce((a, b) => a > b ? a : b),
    );

    return BarChart(
      BarChartData(
        maxY: maxVal * 1.15,
        barTouchData: BarTouchData(enabled: true),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 48,
              getTitlesWidget: (val, _) => Text(
                Formatters.compactCurrency(val),
                style: const TextStyle(fontSize: 10),
              ),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (val, _) {
                final idx = val.toInt();
                if (idx < 0 || idx >= points.length) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(points[idx].label, style: const TextStyle(fontSize: 10)),
                );
              },
            ),
          ),
        ),
        borderData: FlBorderData(show: false),
        gridData: const FlGridData(show: true, drawVerticalLine: false),
        barGroups: [
          for (var i = 0; i < points.length; i++)
            BarChartGroupData(
              x: i,
              barsSpace: 4,
              barRods: [
                BarChartRodData(
                  toY: points[i].revenue,
                  color: AppColors.profit,
                  width: 12,
                  borderRadius: BorderRadius.circular(4),
                ),
                BarChartRodData(
                  toY: points[i].expenses,
                  color: AppColors.expense,
                  width: 12,
                  borderRadius: BorderRadius.circular(4),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
