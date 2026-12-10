import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../providers/auth_provider.dart';
import '../../providers/fleet_providers.dart';
import '../../widgets/empty_state_widget.dart';
import '../../widgets/sync_badge.dart';
import 'expense_form_screen.dart';

class ExpensesScreen extends ConsumerWidget {
  const ExpensesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final expensesAsync = ref.watch(expensesProvider);
    final vehicles = ref.watch(vehiclesProvider).valueOrNull ?? [];
    final filter = ref.watch(expenseFilterProvider);
    final user = ref.watch(authProvider).user;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Expenses'),
        actions: [
          IconButton(
            tooltip: 'Filter by Month',
            icon: const Icon(Icons.calendar_month_outlined),
            onPressed: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: filter.month ?? DateTime.now(),
                firstDate: DateTime(2020),
                lastDate: DateTime.now().add(const Duration(days: 365)),
              );
              if (picked != null) {
                ref.read(expenseFilterProvider.notifier).state =
                    filter.copyWith(month: picked);
              }
            },
          ),
          if (filter.month != null)
            IconButton(
              tooltip: 'Clear Month Filter',
              icon: const Icon(Icons.clear),
              onPressed: () {
                ref.read(expenseFilterProvider.notifier).state =
                    filter.copyWith(clearMonth: true);
              },
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const ExpenseFormScreen()),
        ),
        icon: const Icon(Icons.add),
        label: const Text('Add Expense'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
            child: DropdownButtonFormField<String?>(
              initialValue: filter.vehicleId,
              decoration: const InputDecoration(
                labelText: 'Filter by Vehicle',
                prefixIcon: Icon(Icons.directions_car_outlined),
              ),
              items: [
                const DropdownMenuItem<String?>(
                  value: null,
                  child: Text('All Vehicles'),
                ),
                ...vehicles.map(
                  (v) => DropdownMenuItem<String?>(
                    value: v.id,
                    child: Text('${v.vehicleNumber} • ${v.vehicleName}'),
                  ),
                ),
              ],
              onChanged: (vehId) {
                ref.read(expenseFilterProvider.notifier).state = vehId == null
                    ? filter.copyWith(clearVehicle: true)
                    : filter.copyWith(vehicleId: vehId);
              },
            ),
          ),
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: ['All', ...AppConstants.expenseCategories].map((cat) {
                final selected = filter.category == cat;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(cat),
                    selected: selected,
                    onSelected: (_) {
                      ref.read(expenseFilterProvider.notifier).state =
                          filter.copyWith(category: cat);
                    },
                  ),
                );
              }).toList(),
            ),
          ),
          Expanded(
            child: expensesAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => Center(child: Text('Error: $err')),
              data: (expenses) {
                if (expenses.isEmpty) {
                  return EmptyStateWidget(
                    icon: Icons.account_balance_wallet_outlined,
                    title: 'No Expenses Recorded',
                    message:
                        'Track fuel, driver salaries, maintenance, repairs, tolls, and insurance.',
                    actionLabel: 'Add Expense',
                    onAction: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const ExpenseFormScreen()),
                    ),
                  );
                }

                final total = expenses.fold<double>(0, (sum, e) => sum + e.amount);

                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
                  itemCount: expenses.length + 1,
                  itemBuilder: (context, index) {
                    if (index == 0) {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Card(
                          color: AppColors.expense.withValues(alpha: 0.08),
                          child: ListTile(
                            title: const Text('Filtered Total Expenses'),
                            trailing: Text(
                              Formatters.currency(total),
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 16,
                                color: AppColors.expense,
                              ),
                            ),
                          ),
                        ),
                      );
                    }
                    final exp = expenses[index - 1];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Card(
                        child: ListTile(
                          title: Text(
                            '${exp.category} • ${exp.description}',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${exp.vehicleNumber ?? "General Fleet"} • ${Formatters.date(exp.expenseDate)}',
                              ),
                              const SizedBox(height: 4),
                              SyncBadge(state: exp.syncStatus),
                            ],
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                Formatters.currency(exp.amount),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.expense,
                                ),
                              ),
                              PopupMenuButton<String>(
                                onSelected: (action) async {
                                  if (action == 'edit') {
                                    await Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (_) => ExpenseFormScreen(existing: exp),
                                      ),
                                    );
                                  } else if (action == 'delete' && user != null) {
                                    await ref
                                        .read(expensesProvider.notifier)
                                        .deleteExpense(user.id, exp.id);
                                  }
                                },
                                itemBuilder: (_) => const [
                                  PopupMenuItem(value: 'edit', child: Text('Edit')),
                                  PopupMenuItem(value: 'delete', child: Text('Delete')),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
