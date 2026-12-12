import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/responsive.dart';
import '../../providers/auth_provider.dart';
import '../../providers/fleet_providers.dart';
import '../../widgets/app_dialogs.dart';
import '../../widgets/empty_state_widget.dart';
import '../../widgets/icon_badge.dart';
import '../../widgets/sync_badge.dart';
import 'expense_form_screen.dart';

class ExpensesScreen extends ConsumerWidget {
  const ExpensesScreen({super.key});

  IconData _categoryIcon(String category) {
    switch (category) {
      case 'Fuel':
        return Icons.local_gas_station_rounded;
      case 'Driver Salary':
        return Icons.badge_rounded;
      case 'Vehicle Maintenance':
        return Icons.build_circle_rounded;
      case 'Vehicle Repair':
        return Icons.car_repair_rounded;
      case 'Insurance':
        return Icons.verified_user_rounded;
      case 'Toll':
        return Icons.toll_rounded;
      default:
        return Icons.receipt_rounded;
    }
  }

  Color _categoryColor(String category) {
    switch (category) {
      case 'Fuel':
        return const Color(0xFFB85C2A);
      case 'Driver Salary':
        return AppColors.charcoal;
      case 'Vehicle Maintenance':
        return AppColors.charcoalWarm;
      case 'Vehicle Repair':
        return AppColors.expense;
      case 'Insurance':
        return AppColors.profit;
      case 'Toll':
        return AppColors.warning;
      default:
        return const Color(0xFF6E7064);
    }
  }

  Future<void> _pickDateRange(
    BuildContext context,
    WidgetRef ref,
    ExpenseFilterState filter,
  ) async {
    final now = DateTime.now();
    final initialRange = filter.hasDateRange
        ? DateTimeRange(start: filter.startDate!, end: filter.endDate!)
        : DateTimeRange(start: DateTime(now.year, now.month, 1), end: now);
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: now.add(const Duration(days: 365)),
      initialDateRange: initialRange,
    );
    if (picked != null) {
      ref.read(expenseFilterProvider.notifier).state = filter.copyWith(
        startDate: picked.start,
        endDate: picked.end,
      );
    }
  }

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
            tooltip: 'Select Custom Date Range',
            icon: const Icon(Icons.date_range_rounded),
            onPressed: () => _pickDateRange(context, ref, filter),
          ),
          if (filter.hasDateRange)
            IconButton(
              tooltip: 'Clear Date Range',
              icon: const Icon(Icons.clear),
              onPressed: () {
                ref.read(expenseFilterProvider.notifier).state =
                    filter.copyWith(clearDateRange: true);
              },
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'expenses_fab',
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const ExpenseFormScreen()),
        ),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add Expense'),
      ),
      body: ResponsiveConstrained(
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(
                context.horizontalPadding,
                8,
                context.horizontalPadding,
                6,
              ),
              child: DropdownButtonFormField<String?>(
              isExpanded: true,
              initialValue: filter.vehicleId,
              decoration: const InputDecoration(
                labelText: 'Filter by Vehicle',
                prefixIcon: Icon(Icons.directions_car_outlined),
              ),
              items: [
                const DropdownMenuItem<String?>(
                  value: null,
                  child: Text('All Vehicles', overflow: TextOverflow.ellipsis),
                ),
                ...vehicles.map(
                  (v) => DropdownMenuItem<String?>(
                    value: v.id,
                    child: Text(
                      '${v.vehicleNumber} • ${v.vehicleName}',
                      overflow: TextOverflow.ellipsis,
                    ),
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
              padding: EdgeInsets.symmetric(horizontal: context.horizontalPadding),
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
                  padding: EdgeInsets.fromLTRB(
                    context.horizontalPadding,
                    8,
                    context.horizontalPadding,
                    88 + context.safePadding.bottom,
                  ),
                  itemCount: expenses.length + 1,
                  itemBuilder: (context, index) {
                    if (index == 0) {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Container(
                          decoration: BoxDecoration(
                            color: AppColors.expense.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: AppColors.expense.withValues(alpha: 0.22),
                            ),
                          ),
                          child: ListTile(
                            leading: const IconBadge(
                              icon: Icons.account_balance_wallet_rounded,
                              color: AppColors.expense,
                            ),
                            title: const Text(
                              'Filtered Total Expenses',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                            subtitle: filter.hasDateRange
                                ? Text(
                                    '${Formatters.date(filter.startDate!)} – ${Formatters.date(filter.endDate!)}',
                                  )
                                : null,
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
                          leading: IconBadge(
                            icon: _categoryIcon(exp.category),
                            color: _categoryColor(exp.category),
                          ),
                          title: Text(
                            '${exp.category} • ${exp.description}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${exp.vehicleNumber ?? "General Fleet"} • ${Formatters.date(exp.expenseDate)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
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
                                    final confirm = await showDeleteExpenseDialog(
                                      context,
                                      exp,
                                    );
                                    if (confirm) {
                                      await ref
                                          .read(expensesProvider.notifier)
                                          .deleteExpense(user.id, exp.id);
                                    }
                                  }
                                },
                                itemBuilder: (_) => [
                                  appPopupMenuItem(
                                    value: 'edit',
                                    icon: Icons.edit_outlined,
                                    label: 'Edit',
                                  ),
                                  appPopupMenuItem(
                                    value: 'delete',
                                    icon: Icons.delete_outline_rounded,
                                    label: 'Delete',
                                    color: AppColors.expense,
                                  ),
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
      ),
    );
  }
}
