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
                child: Icon(
                  s.pendingCount == 0
                      ? Icons.cloud_done_rounded
                      : Icons.cloud_sync_rounded,
                ),
              ),
            ),
            loading: () => const SizedBox.shrink(),
            error: (_, _) => const SizedBox.shrink(),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: IconButton.filledTonal(
              tooltip: 'New Invoice',
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const InvoiceFormScreen()),
              ),
              icon: const Icon(Icons.add_rounded),
            ),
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
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: isProfitPositive
                  ? const [
                      AppColors.charcoal,
                      AppColors.charcoalWarm,
                    ]
                  : const [
                      Color(0xFF6E2620),
                      AppColors.expense,
                    ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(22),
            boxShadow: [
              BoxShadow(
                color: (isProfitPositive ? AppColors.charcoal : AppColors.expense)
                    .withValues(alpha: 0.24),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.beige.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: AppColors.beige.withValues(alpha: 0.22),
                      ),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.auto_graph_rounded,
                          color: AppColors.beige,
                          size: 14,
                        ),
                        SizedBox(width: 6),
                        Text(
                          'NET PROFIT • PERIOD',
                          style: TextStyle(
                            color: AppColors.beige,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.6,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    isProfitPositive
                        ? Icons.trending_up_rounded
                        : Icons.trending_down_rounded,
                    color: isProfitPositive
                        ? const Color(0xFF9BD1A6)
                        : Colors.white70,
                    size: 22,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                Formatters.currency(summary.netProfit),
                style: const TextStyle(
                  color: AppColors.beige,
                  fontSize: 30,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.6,
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: _HeroMetric(
                      icon: Icons.arrow_upward_rounded,
                      label: 'Completed Revenue',
                      value: Formatters.currency(summary.totalRevenue),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _HeroMetric(
                      icon: Icons.arrow_downward_rounded,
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
                  icon: Icons.account_balance_wallet_rounded,
                  color: AppColors.profit,
                ),
                SummaryCard(
                  title: 'Total Expenses',
                  value: Formatters.compactCurrency(summary.totalExpenses),
                  subtitle: 'All fleet costs',
                  icon: Icons.payments_rounded,
                  color: AppColors.expense,
                ),
                SummaryCard(
                  title: 'Pending Payments',
                  value: Formatters.compactCurrency(summary.pendingPaymentsAmount),
                  subtitle: '${summary.pendingPaymentsCount} unpaid invoice(s)',
                  icon: Icons.hourglass_top_rounded,
                  color: AppColors.warning,
                ),
                SummaryCard(
                  title: 'Total Invoices',
                  value: '${summary.totalInvoices}',
                  subtitle: 'In selected period',
                  icon: Icons.receipt_long_rounded,
                  color: AppColors.charcoal,
                ),
                SummaryCard(
                  title: 'Total Vehicles',
                  value: '${summary.totalVehicles}',
                  subtitle: 'Registered fleet',
                  icon: Icons.directions_car_filled_rounded,
                  color: AppColors.charcoalWarm,
                ),
                SummaryCard(
                  title: 'Net Margin',
                  value: summary.totalRevenue > 0
                      ? '${((summary.netProfit / summary.totalRevenue) * 100).toStringAsFixed(1)}%'
                      : '0.0%',
                  subtitle: 'Profitability ratio',
                  icon: Icons.donut_large_rounded,
                  color: AppColors.profit,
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
  final IconData icon;
  final String label;
  final String value;
  const _HeroMetric({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 12, color: Colors.white70),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white70, fontSize: 11),
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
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
