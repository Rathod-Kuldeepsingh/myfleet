import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/utils/formatters.dart';
import '../../../domain/entities/expense.dart';
import '../../../domain/entities/vehicle.dart';
import '../../providers/auth_provider.dart';
import '../../providers/fleet_providers.dart';

class ExpenseFormScreen extends ConsumerStatefulWidget {
  final Expense? existing;
  const ExpenseFormScreen({super.key, this.existing});

  @override
  ConsumerState<ExpenseFormScreen> createState() => _ExpenseFormScreenState();
}

class _ExpenseFormScreenState extends ConsumerState<ExpenseFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _amountCtrl;
  late TextEditingController _descCtrl;
  late TextEditingController _notesCtrl;
  late String _category;
  String? _vehicleId;
  String? _vehicleNumber;
  late DateTime _expenseDate;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _amountCtrl = TextEditingController(text: e != null ? e.amount.toString() : '');
    _descCtrl = TextEditingController(text: e?.description ?? '');
    _notesCtrl = TextEditingController(text: e?.notes ?? '');
    _category = e?.category ?? AppConstants.expenseCategories.first;
    _vehicleId = e?.vehicleId;
    _vehicleNumber = e?.vehicleNumber;
    _expenseDate = e?.expenseDate ?? DateTime.now();
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _descCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final user = ref.read(authProvider).user;
    if (user == null) return;

    setState(() => _saving = true);
    try {
      final now = DateTime.now().toUtc();
      final existing = widget.existing;
      final expense = Expense(
        id: existing?.id ?? const Uuid().v4(),
        userId: user.id,
        vehicleId: _vehicleId,
        vehicleNumber: _vehicleNumber,
        category: _category,
        amount: double.parse(_amountCtrl.text.trim()),
        expenseDate: _expenseDate,
        description: _descCtrl.text.trim(),
        notes: _notesCtrl.text.trim().isEmpty ? null : _notesCtrl.text.trim(),
        syncStatus: SyncState.pending,
        createdAt: existing?.createdAt ?? now,
        updatedAt: now,
      );
      await ref.read(expensesProvider.notifier).saveExpense(expense);
      if (mounted) Navigator.of(context).pop();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final vehicles = ref.watch(vehiclesProvider).valueOrNull ?? [];
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.existing == null ? 'Add Expense' : 'Edit Expense'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DropdownButtonFormField<String>(
                initialValue: _category,
                decoration: const InputDecoration(labelText: 'Expense Category'),
                items: AppConstants.expenseCategories
                    .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                    .toList(),
                onChanged: (v) => setState(() => _category = v ?? _category),
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<String?>(
                initialValue: _vehicleId,
                decoration: const InputDecoration(labelText: 'Vehicle (Optional)'),
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('General Fleet Expense'),
                  ),
                  ...vehicles.map(
                    (v) => DropdownMenuItem<String?>(
                      value: v.id,
                      child: Text('${v.vehicleNumber} • ${v.vehicleName}'),
                    ),
                  ),
                ],
                onChanged: (vehId) {
                  setState(() {
                    _vehicleId = vehId;
                    _vehicleNumber = vehId == null
                        ? null
                        : vehicles
                            .firstWhere((v) => v.id == vehId)
                            .vehicleNumber;
                  });
                },
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _amountCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Amount (₹) *',
                  prefixIcon: Icon(Icons.currency_rupee),
                ),
                validator: (v) {
                  final parsed = double.tryParse(v ?? '');
                  if (parsed == null || parsed <= 0) {
                    return 'Enter a valid amount greater than 0';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 14),
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(color: Colors.grey.shade300),
                ),
                title: const Text('Expense Date'),
                subtitle: Text(Formatters.date(_expenseDate)),
                trailing: const Icon(Icons.calendar_today_outlined),
                onTap: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _expenseDate,
                    firstDate: DateTime(2020),
                    lastDate: DateTime.now().add(const Duration(days: 365)),
                  );
                  if (picked != null) setState(() => _expenseDate = picked);
                },
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _descCtrl,
                decoration: const InputDecoration(labelText: 'Description *'),
                validator: (v) => v == null || v.trim().isEmpty
                    ? 'Description is required'
                    : null,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _notesCtrl,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'Notes'),
              ),
              const SizedBox(height: 22),
              FilledButton(
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Save Expense'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
