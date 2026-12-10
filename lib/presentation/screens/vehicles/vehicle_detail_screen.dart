import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/responsive.dart';
import '../../../domain/entities/vehicle.dart';
import '../../providers/fleet_providers.dart';
import '../../widgets/summary_card.dart';
import 'vehicle_form_screen.dart';

class VehicleDetailScreen extends ConsumerWidget {
  final Vehicle vehicle;
  const VehicleDetailScreen({super.key, required this.vehicle});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final invoices = ref.watch(invoicesProvider).valueOrNull ?? [];
    final expenses = ref.watch(expensesProvider).valueOrNull ?? [];

    final vehInvoices = invoices
        .where((i) => i.vehicleId == vehicle.id || i.vehicleNumber == vehicle.vehicleNumber)
        .toList();
    final vehExpenses = expenses
        .where((e) => e.vehicleId == vehicle.id || e.vehicleNumber == vehicle.vehicleNumber)
        .toList();

    final earnings = vehInvoices
        .where((i) => i.paymentStatus == 'Completed')
        .fold<double>(0, (sum, i) => sum + i.totalAmount);
    final totalExpense = vehExpenses.fold<double>(0, (sum, e) => sum + e.amount);
    final netProfit = earnings - totalExpense;

    return Scaffold(
      appBar: AppBar(
        title: Text(vehicle.vehicleNumber),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => VehicleFormScreen(existing: vehicle)),
            ),
          ),
        ],
      ),
      body: ResponsiveConstrained(
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            context.horizontalPadding,
            16,
            context.horizontalPadding,
            24 + context.safePadding.bottom,
          ),
          children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    vehicle.vehicleName,
                    style: Theme.of(context)
                        .textTheme
                        .titleLarge
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  Text('${vehicle.vehicleType} • Model: ${vehicle.model}'),
                  Text('Status: ${vehicle.status}'),
                  if (vehicle.registrationDate != null)
                    Text('Registered: ${Formatters.date(vehicle.registrationDate!)}'),
                  if (vehicle.insuranceDetails != null)
                    Text('Insurance: ${vehicle.insuranceDetails}'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          GridView.count(
            crossAxisCount: context.gridColumns(compact: 3, medium: 3, expanded: 3),
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 8,
            childAspectRatio: context.isCompact ? 0.85 : 1.35,
            children: [
              SummaryCard(
                title: 'Earnings',
                value: Formatters.compactCurrency(earnings),
                icon: Icons.trending_up,
                color: AppColors.profit,
              ),
              SummaryCard(
                title: 'Expenses',
                value: Formatters.compactCurrency(totalExpense),
                icon: Icons.money_off,
                color: AppColors.expense,
              ),
              SummaryCard(
                title: 'Net Profit',
                value: Formatters.compactCurrency(netProfit),
                icon: Icons.account_balance_wallet_outlined,
                color: netProfit >= 0 ? AppColors.primary : AppColors.expense,
              ),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            'Trip & Invoice History (${vehInvoices.length})',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          if (vehInvoices.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(14),
                child: Text('No invoices recorded for this vehicle yet.'),
              ),
            )
          else
            Card(
              child: Column(
                children: vehInvoices.map((inv) {
                  return ListTile(
                    title: Text('${inv.invoiceNumber} • ${inv.customerName}'),
                    subtitle: Text(
                      '${Formatters.date(inv.invoiceDate)} • ${inv.totalKm.toStringAsFixed(0)} km',
                    ),
                    trailing: Text(
                      Formatters.currency(inv.totalAmount),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  );
                }).toList(),
              ),
            ),
          const SizedBox(height: 18),
          Text(
            'Expense History (${vehExpenses.length})',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          if (vehExpenses.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(14),
                child: Text('No expenses recorded for this vehicle yet.'),
              ),
            )
          else
            Card(
              child: Column(
                children: vehExpenses.map((exp) {
                  return ListTile(
                    title: Text('${exp.category} • ${exp.description}'),
                    subtitle: Text(Formatters.date(exp.expenseDate)),
                    trailing: Text(
                      Formatters.currency(exp.amount),
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppColors.expense,
                      ),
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
