import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/utils/formatters.dart';
import '../../../domain/entities/invoice.dart';
import '../../../domain/entities/vehicle.dart';
import '../../providers/app_providers.dart';
import '../../providers/auth_provider.dart';
import '../../providers/fleet_providers.dart';

class InvoiceFormScreen extends ConsumerStatefulWidget {
  final Invoice? existing;
  const InvoiceFormScreen({super.key, this.existing});

  @override
  ConsumerState<InvoiceFormScreen> createState() => _InvoiceFormScreenState();
}

class _InvoiceFormScreenState extends ConsumerState<InvoiceFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _invNumCtrl;
  late TextEditingController _customerNameCtrl;
  late TextEditingController _customerAddrCtrl;
  late TextEditingController _guestNameCtrl;
  late TextEditingController _vehicleNumCtrl;
  late TextEditingController _totalKmCtrl;
  late TextEditingController _perKmRateCtrl;
  late TextEditingController _perHourRateCtrl;
  late TextEditingController _extraKmCtrl;
  late TextEditingController _tollTaxCtrl;
  late TextEditingController _additionalCtrl;

  late DateTime _invoiceDate;
  late DateTime _startDateTime;
  late DateTime _endDateTime;
  String? _selectedVehicleId;
  late String _vehicleType;
  late String _paymentStatus;
  late String _paymentMethod;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _invNumCtrl = TextEditingController(text: e?.invoiceNumber ?? '');
    _customerNameCtrl = TextEditingController(text: e?.customerName ?? '');
    _customerAddrCtrl = TextEditingController(text: e?.customerAddress ?? '');
    _guestNameCtrl = TextEditingController(text: e?.guestName ?? '');
    _vehicleNumCtrl = TextEditingController(text: e?.vehicleNumber ?? '');
    _totalKmCtrl = TextEditingController(text: e != null ? e.totalKm.toString() : '0');
    _perKmRateCtrl = TextEditingController(text: e != null ? e.perKmRate.toString() : '14');
    _perHourRateCtrl = TextEditingController(text: e != null ? e.perHourRate.toString() : '0');
    _extraKmCtrl = TextEditingController(text: e != null ? e.extraKm.toString() : '0');
    _tollTaxCtrl = TextEditingController(text: e != null ? e.tollAndTax.toString() : '0');
    _additionalCtrl = TextEditingController(
      text: e != null ? e.additionalCharges.toString() : '0',
    );

    _invoiceDate = e?.invoiceDate ?? DateTime.now();
    _startDateTime = e?.startDateTime ?? DateTime.now().subtract(const Duration(hours: 4));
    _endDateTime = e?.endDateTime ?? DateTime.now();
    _selectedVehicleId = e?.vehicleId;
    _vehicleType = e?.vehicleType ?? AppConstants.vehicleTypes.first;
    _paymentStatus = e?.paymentStatus ?? AppConstants.paymentStatuses.first;
    _paymentMethod = e?.paymentMethod ?? AppConstants.paymentMethods.first;

    if (e == null) {
      _loadNextInvoiceNumber();
    }
  }

  Future<void> _loadNextInvoiceNumber() async {
    final user = ref.read(authProvider).user;
    if (user == null) return;
    final nextNum = await ref.read(invoiceDaoProvider).generateNextInvoiceNumber(user.id);
    if (mounted && _invNumCtrl.text.isEmpty) {
      setState(() => _invNumCtrl.text = nextNum);
    }
  }

  @override
  void dispose() {
    _invNumCtrl.dispose();
    _customerNameCtrl.dispose();
    _customerAddrCtrl.dispose();
    _guestNameCtrl.dispose();
    _vehicleNumCtrl.dispose();
    _totalKmCtrl.dispose();
    _perKmRateCtrl.dispose();
    _perHourRateCtrl.dispose();
    _extraKmCtrl.dispose();
    _tollTaxCtrl.dispose();
    _additionalCtrl.dispose();
    super.dispose();
  }

  double get _computedTotal {
    final totalKm = double.tryParse(_totalKmCtrl.text) ?? 0;
    final perKm = double.tryParse(_perKmRateCtrl.text) ?? 0;
    final perHr = double.tryParse(_perHourRateCtrl.text) ?? 0;
    final extraKm = double.tryParse(_extraKmCtrl.text) ?? 0;
    final toll = double.tryParse(_tollTaxCtrl.text) ?? 0;
    final add = double.tryParse(_additionalCtrl.text) ?? 0;
    final hours = _endDateTime.difference(_startDateTime).inMinutes / 60.0;
    return Invoice.calculateTotal(
      totalKm: totalKm,
      perKmRate: perKm,
      perHourRate: perHr,
      hours: hours > 0 ? hours : 0,
      extraKm: extraKm,
      tollAndTax: toll,
      additionalCharges: add,
    );
  }

  Future<void> _pickDateTime({required bool isStart}) async {
    final initial = isStart ? _startDateTime : _endDateTime;
    final date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (time == null) return;
    final combined = DateTime(date.year, date.month, date.day, time.hour, time.minute);
    setState(() {
      if (isStart) {
        _startDateTime = combined;
      } else {
        _endDateTime = combined;
      }
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final user = ref.read(authProvider).user;
    if (user == null) return;

    setState(() => _saving = true);
    try {
      final now = DateTime.now().toUtc();
      final existing = widget.existing;
      final invoice = Invoice(
        id: existing?.id ?? const Uuid().v4(),
        userId: user.id,
        invoiceNumber: _invNumCtrl.text.trim(),
        invoiceDate: _invoiceDate,
        customerName: _customerNameCtrl.text.trim(),
        customerAddress: _customerAddrCtrl.text.trim(),
        guestName:
            _guestNameCtrl.text.trim().isEmpty ? null : _guestNameCtrl.text.trim(),
        vehicleId: _selectedVehicleId,
        vehicleNumber: _vehicleNumCtrl.text.trim().toUpperCase(),
        vehicleType: _vehicleType,
        startDateTime: _startDateTime,
        endDateTime: _endDateTime,
        totalKm: double.tryParse(_totalKmCtrl.text) ?? 0,
        perKmRate: double.tryParse(_perKmRateCtrl.text) ?? 0,
        perHourRate: double.tryParse(_perHourRateCtrl.text) ?? 0,
        extraKm: double.tryParse(_extraKmCtrl.text) ?? 0,
        tollAndTax: double.tryParse(_tollTaxCtrl.text) ?? 0,
        additionalCharges: double.tryParse(_additionalCtrl.text) ?? 0,
        totalAmount: _computedTotal,
        paymentStatus: _paymentStatus,
        paymentMethod: _paymentMethod,
        cloudPdfPath: existing?.cloudPdfPath,
        syncStatus: SyncState.pending,
        createdAt: existing?.createdAt ?? now,
        updatedAt: now,
      );

      await ref.read(invoicesProvider.notifier).saveInvoiceAndGeneratePdf(invoice);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Invoice & PDF saved locally; cloud sync queued.'),
          ),
        );
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to save invoice: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final vehicles = ref.watch(vehiclesProvider).valueOrNull ?? [];
    void rebuildListener(String _) => setState(() {});

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.existing == null ? 'Create Invoice' : 'Edit Invoice'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _invNumCtrl,
                    decoration: const InputDecoration(labelText: 'Invoice Number *'),
                    validator: (v) =>
                        v == null || v.trim().isEmpty ? 'Required' : null,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ListTile(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(color: Colors.grey.shade300),
                    ),
                    title: const Text('Invoice Date', style: TextStyle(fontSize: 12)),
                    subtitle: Text(Formatters.date(_invoiceDate)),
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: _invoiceDate,
                        firstDate: DateTime(2020),
                        lastDate: DateTime.now().add(const Duration(days: 365)),
                      );
                      if (picked != null) setState(() => _invoiceDate = picked);
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _customerNameCtrl,
              decoration: const InputDecoration(labelText: 'Customer Name *'),
              validator: (v) =>
                  v == null || v.trim().isEmpty ? 'Customer name is required' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _customerAddrCtrl,
              decoration: const InputDecoration(labelText: 'Customer Address'),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _guestNameCtrl,
              decoration: const InputDecoration(labelText: 'Guest / Passenger Name'),
            ),
            const SizedBox(height: 14),

            if (vehicles.isNotEmpty)
              DropdownButtonFormField<String?>(
                initialValue: _selectedVehicleId,
                decoration: const InputDecoration(labelText: 'Select Fleet Vehicle'),
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('Custom / Unlisted Vehicle'),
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
                    _selectedVehicleId = vehId;
                    if (vehId != null) {
                      final match = vehicles.firstWhere((v) => v.id == vehId);
                      _vehicleNumCtrl.text = match.vehicleNumber;
                      _vehicleType = match.vehicleType;
                    }
                  });
                },
              ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _vehicleNumCtrl,
                    textCapitalization: TextCapitalization.characters,
                    decoration: const InputDecoration(labelText: 'Vehicle Number *'),
                    validator: (v) =>
                        v == null || v.trim().isEmpty ? 'Required' : null,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _vehicleType,
                    decoration: const InputDecoration(labelText: 'Vehicle Type'),
                    items: AppConstants.vehicleTypes
                        .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                        .toList(),
                    onChanged: (v) => setState(() => _vehicleType = v ?? _vehicleType),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _pickDateTime(isStart: true),
                    icon: const Icon(Icons.play_arrow_outlined),
                    label: Text(
                      'Start: ${Formatters.dateTime(_startDateTime)}',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _pickDateTime(isStart: false),
                    icon: const Icon(Icons.stop_outlined),
                    label: Text(
                      'End: ${Formatters.dateTime(_endDateTime)}',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _totalKmCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'Total KM'),
                    onChanged: rebuildListener,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _perKmRateCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'Per KM Rate (₹)'),
                    onChanged: rebuildListener,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _perHourRateCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'Per Hour Rate (₹)'),
                    onChanged: rebuildListener,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _extraKmCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'Extra KM'),
                    onChanged: rebuildListener,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _tollTaxCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'Toll & Tax (₹)'),
                    onChanged: rebuildListener,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _additionalCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'Additional Charges (₹)'),
                    onChanged: rebuildListener,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _paymentStatus,
                    decoration: const InputDecoration(labelText: 'Payment Status'),
                    items: AppConstants.paymentStatuses
                        .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                        .toList(),
                    onChanged: (v) => setState(() => _paymentStatus = v ?? _paymentStatus),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _paymentMethod,
                    decoration: const InputDecoration(labelText: 'Payment Method'),
                    items: AppConstants.paymentMethods
                        .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                        .toList(),
                    onChanged: (v) => setState(() => _paymentMethod = v ?? _paymentMethod),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Card(
              color: Theme.of(context).colorScheme.primaryContainer.withValues(alpha: 0.4),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Computed Total Amount',
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                    ),
                    Text(
                      Formatters.currency(_computedTotal),
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 20,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: const Icon(Icons.picture_as_pdf),
              label: Text(
                _saving ? 'Saving & Generating PDF...' : 'Save Invoice & Generate PDF',
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
