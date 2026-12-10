import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/responsive.dart';
import '../../../domain/entities/invoice.dart';
import '../../../domain/entities/vehicle.dart';
import '../../providers/app_providers.dart';
import '../../providers/auth_provider.dart';
import '../../providers/fleet_providers.dart';
import '../../widgets/icon_badge.dart';

class InvoiceFormScreen extends ConsumerStatefulWidget {
  final Invoice? existing;
  const InvoiceFormScreen({super.key, this.existing});

  @override
  ConsumerState<InvoiceFormScreen> createState() => _InvoiceFormScreenState();
}

class _InvoiceFormScreenState extends ConsumerState<InvoiceFormScreen> {
  final _formKey = GlobalKey<FormState>();

  // Schedule & Number
  late String _invoiceNumber;
  late DateTime _invoiceDate;
  late DateTime _startDateTime;
  late DateTime _endDateTime;

  // Client & Passenger
  late TextEditingController _customerNameCtrl;
  late TextEditingController _bookedByCtrl;
  late TextEditingController _guestNameCtrl;
  late TextEditingController _customerAddrCtrl;

  // Vehicle & Route
  late TextEditingController _tripDescCtrl;
  late TextEditingController _vehicleNumCtrl;
  late TextEditingController _startKmCtrl;
  late TextEditingController _closeKmCtrl;
  String? _selectedVehicleId;
  late String _vehicleType;

  // Fare & Duty Breakdown
  late String _dutyType;
  late TextEditingController _localBaseCtrl;
  late TextEditingController _totalKmCtrl;
  late TextEditingController _perKmRateCtrl;
  late TextEditingController _dailyAllowanceCtrl;
  late TextEditingController _tollTaxCtrl;
  late TextEditingController _withdrawalCtrl;
  late TextEditingController _extraKmCtrl;
  late TextEditingController _extraHoursCtrl;
  late TextEditingController _extraHourRateCtrl;

  // Payment
  late String _paymentStatus;
  late String _paymentMethod;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _invoiceNumber = e?.invoiceNumber ?? '1';
    _invoiceDate = e?.invoiceDate ?? DateTime.now();
    _startDateTime = e?.startDateTime ?? DateTime.now().subtract(const Duration(hours: 4));
    _endDateTime = e?.endDateTime ?? DateTime.now();

    _customerNameCtrl = TextEditingController(text: e?.customerName ?? '');
    _bookedByCtrl = TextEditingController(text: e?.bookedBy ?? '');
    _guestNameCtrl = TextEditingController(text: e?.guestName ?? '');
    _customerAddrCtrl = TextEditingController(text: e?.customerAddress ?? '');

    _tripDescCtrl = TextEditingController(text: e?.tripDescription ?? '');
    _vehicleNumCtrl = TextEditingController(text: e?.vehicleNumber ?? '');
    _startKmCtrl = TextEditingController(
      text: e != null && e.startingKm > 0 ? e.startingKm.toStringAsFixed(0) : '0',
    );
    _closeKmCtrl = TextEditingController(
      text: e != null && e.closingKm > 0 ? e.closingKm.toStringAsFixed(0) : '0',
    );
    _selectedVehicleId = e?.vehicleId;
    _vehicleType = e?.vehicleType ?? AppConstants.vehicleTypes.first;

    _dutyType = e?.dutyType ?? AppConstants.dutyTypes.first;
    _localBaseCtrl = TextEditingController(
      text: e != null ? e.localBaseFare.toStringAsFixed(2) : '0.00',
    );
    String compactNum(double v) =>
        v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

    _totalKmCtrl = TextEditingController(
      text: e != null ? compactNum(e.totalKm) : '0',
    );
    _perKmRateCtrl = TextEditingController(
      text: e != null ? e.perKmRate.toStringAsFixed(2) : '0.00',
    );
    _dailyAllowanceCtrl = TextEditingController(
      text: e != null ? e.dailyAllowance.toStringAsFixed(2) : '0.00',
    );
    _tollTaxCtrl = TextEditingController(
      text: e != null ? e.tollAndTax.toStringAsFixed(2) : '0.00',
    );
    _withdrawalCtrl = TextEditingController(
      text: e != null ? e.officeWithdrawal.toStringAsFixed(2) : '0.00',
    );
    _extraKmCtrl = TextEditingController(
      text: e != null ? compactNum(e.extraKm) : '0',
    );
    _extraHoursCtrl = TextEditingController(
      text: e != null ? compactNum(e.extraHours) : '0',
    );
    _extraHourRateCtrl = TextEditingController(
      text: e != null ? e.extraHourRate.toStringAsFixed(2) : '0.00',
    );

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
    if (mounted) {
      setState(() => _invoiceNumber = nextNum);
    }
  }

  @override
  void dispose() {
    _customerNameCtrl.dispose();
    _bookedByCtrl.dispose();
    _guestNameCtrl.dispose();
    _customerAddrCtrl.dispose();
    _tripDescCtrl.dispose();
    _vehicleNumCtrl.dispose();
    _startKmCtrl.dispose();
    _closeKmCtrl.dispose();
    _localBaseCtrl.dispose();
    _totalKmCtrl.dispose();
    _perKmRateCtrl.dispose();
    _dailyAllowanceCtrl.dispose();
    _tollTaxCtrl.dispose();
    _withdrawalCtrl.dispose();
    _extraKmCtrl.dispose();
    _extraHoursCtrl.dispose();
    _extraHourRateCtrl.dispose();
    super.dispose();
  }

  void _syncOdometerToTotalKm() {
    final startKm = double.tryParse(_startKmCtrl.text) ?? 0;
    final closeKm = double.tryParse(_closeKmCtrl.text) ?? 0;
    if (closeKm > startKm && startKm >= 0) {
      _totalKmCtrl.text = (closeKm - startKm).toStringAsFixed(0);
    }
    setState(() {});
  }

  double get _computedTotal {
    return Invoice.calculateTotal(
      dutyType: _dutyType,
      localBaseFare: double.tryParse(_localBaseCtrl.text) ?? 0,
      totalKm: double.tryParse(_totalKmCtrl.text) ?? 0,
      perKmRate: double.tryParse(_perKmRateCtrl.text) ?? 0,
      extraKm: double.tryParse(_extraKmCtrl.text) ?? 0,
      extraHours: double.tryParse(_extraHoursCtrl.text) ?? 0,
      extraHourRate: double.tryParse(_extraHourRateCtrl.text) ?? 0,
      dailyAllowance: double.tryParse(_dailyAllowanceCtrl.text) ?? 0,
      tollAndTax: double.tryParse(_tollTaxCtrl.text) ?? 0,
      officeWithdrawal: double.tryParse(_withdrawalCtrl.text) ?? 0,
    );
  }

  Future<void> _pickDate({required bool isStart}) async {
    final current = isStart ? _startDateTime : _endDateTime;
    final picked = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked == null) return;
    setState(() {
      final updated = DateTime(
        picked.year,
        picked.month,
        picked.day,
        current.hour,
        current.minute,
      );
      if (isStart) {
        _startDateTime = updated;
      } else {
        _endDateTime = updated;
      }
    });
  }

  Future<void> _pickTime({required bool isStart}) async {
    final current = isStart ? _startDateTime : _endDateTime;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(current),
    );
    if (picked == null) return;
    setState(() {
      final updated = DateTime(
        current.year,
        current.month,
        current.day,
        picked.hour,
        picked.minute,
      );
      if (isStart) {
        _startDateTime = updated;
      } else {
        _endDateTime = updated;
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
      final assignedNumber = existing?.invoiceNumber ??
          await ref.read(invoiceDaoProvider).generateNextInvoiceNumber(user.id);
      final invoice = Invoice(
        id: existing?.id ?? const Uuid().v4(),
        userId: user.id,
        invoiceNumber: assignedNumber,
        invoiceDate: existing?.invoiceDate ?? DateTime.now(),
        customerName: _customerNameCtrl.text.trim(),
        customerAddress: _customerAddrCtrl.text.trim(),
        bookedBy:
            _bookedByCtrl.text.trim().isEmpty ? null : _bookedByCtrl.text.trim(),
        guestName:
            _guestNameCtrl.text.trim().isEmpty ? null : _guestNameCtrl.text.trim(),
        vehicleId: _selectedVehicleId,
        vehicleNumber: _vehicleNumCtrl.text.trim().toUpperCase(),
        vehicleType: _vehicleType,
        dutyType: _dutyType,
        tripDescription: _tripDescCtrl.text.trim(),
        startDateTime: _startDateTime,
        endDateTime: _endDateTime,
        startingKm: double.tryParse(_startKmCtrl.text) ?? 0,
        closingKm: double.tryParse(_closeKmCtrl.text) ?? 0,
        totalKm: double.tryParse(_totalKmCtrl.text) ?? 0,
        perKmRate: double.tryParse(_perKmRateCtrl.text) ?? 0,
        localBaseFare: double.tryParse(_localBaseCtrl.text) ?? 0,
        dailyAllowance: double.tryParse(_dailyAllowanceCtrl.text) ?? 0,
        officeWithdrawal: double.tryParse(_withdrawalCtrl.text) ?? 0,
        extraKm: double.tryParse(_extraKmCtrl.text) ?? 0,
        extraHours: double.tryParse(_extraHoursCtrl.text) ?? 0,
        extraHourRate: double.tryParse(_extraHourRateCtrl.text) ?? 0,
        tollAndTax: double.tryParse(_tollTaxCtrl.text) ?? 0,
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
    final theme = Theme.of(context);
    void rebuildListener(String _) => setState(() {});

    final durationText = Formatters.durationHrMin(_startDateTime, _endDateTime);
    final totalDays = Formatters.totalTripDays(_startDateTime, _endDateTime);

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.existing == null ? 'New Invoice' : 'Edit Invoice'),
            Text(
              'Create and save invoice to cloud',
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
      body: ResponsiveConstrained(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: EdgeInsets.fromLTRB(
              context.horizontalPadding,
              12,
              context.horizontalPadding,
              28 + context.keyboardInset,
            ),
            children: [
              // 1. Invoice & Schedule
              _SectionCard(
                title: 'Invoice & Schedule',
                subtitle: 'Invoice number and trip schedule',
                icon: Icons.receipt_long_rounded,
                color: const Color(0xFF3B82F6),
                children: [
                  // Invoice Number Box with Auto-Assigned Pill
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: theme.colorScheme.outlineVariant),
                    ),
                    child: Row(
                      children: [
                        const IconBadge(
                          icon: Icons.tag_rounded,
                          color: Color(0xFF3B82F6),
                          size: 18,
                          padding: 8,
                          borderRadius: 10,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Invoice Number',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '# $_invoiceNumber',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 16,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Invoice Date: ${Formatters.slashDate(_invoiceDate)}',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF59E0B).withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: const Color(0xFFF59E0B).withValues(alpha: 0.45),
                            ),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.auto_awesome_rounded,
                                size: 13,
                                color: Color(0xFFD97706),
                              ),
                              SizedBox(width: 4),
                              Text(
                                'Auto-Assigned',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFFD97706),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  const _SubgroupLabel('DEPARTURE (START)'),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: _PickerField(
                          label: 'Start Date',
                          value: Formatters.slashDate(_startDateTime),
                          icon: Icons.calendar_today_rounded,
                          onTap: () => _pickDate(isStart: true),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _PickerField(
                          label: 'Start Time',
                          value: Formatters.time12(_startDateTime),
                          icon: Icons.access_time_rounded,
                          onTap: () => _pickTime(isStart: true),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  const _SubgroupLabel('RETURN (CLOSING)'),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: _PickerField(
                          label: 'End Date',
                          value: Formatters.slashDate(_endDateTime),
                          icon: Icons.calendar_today_rounded,
                          onTap: () => _pickDate(isStart: false),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _PickerField(
                          label: 'End Time',
                          value: Formatters.time12(_endDateTime),
                          icon: Icons.access_time_rounded,
                          onTap: () => _pickTime(isStart: false),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Total Hours Auto Row
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: theme.colorScheme.outlineVariant),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.timer_outlined,
                          size: 18,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            '$durationText  •  $totalDays Day${totalDays > 1 ? 's' : ''}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.primaryContainer,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            'Auto',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: theme.colorScheme.primary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // 2. Client & Passenger
              _SectionCard(
                title: 'Client & Passenger',
                subtitle: 'Billed party and passenger details',
                icon: Icons.person_outline_rounded,
                color: const Color(0xFF4F46E5),
                children: [
                  TextFormField(
                    controller: _customerNameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'M/s. (Receiver / Billed Company) *',
                      hintText: 'e.g. Acme Corp or John Doe',
                      prefixIcon: Icon(Icons.business_rounded),
                    ),
                    validator: (v) => v == null || v.trim().isEmpty
                        ? 'Billed party name is required'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _bookedByCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Booked By (Optional)',
                      hintText: 'e.g. Mr. Patel / Travel Desk',
                      prefixIcon: Icon(Icons.contact_page_outlined),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _guestNameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Used By (Guest / Passenger Name)',
                      hintText: 'e.g. Mr. Sharma',
                      prefixIcon: Icon(Icons.person_rounded),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _customerAddrCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Pickup / Destination Address *',
                      hintText: 'e.g. Terminal 2, Mumbai Airport',
                      prefixIcon: Icon(Icons.location_on_outlined),
                    ),
                    validator: (v) => v == null || v.trim().isEmpty
                        ? 'Address is required'
                        : null,
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // 3. Vehicle & Route
              _SectionCard(
                title: 'Vehicle & Route',
                subtitle: 'Cab information and trip route',
                icon: Icons.directions_car_rounded,
                color: AppColors.secondary,
                children: [
                  TextFormField(
                    controller: _tripDescCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Trip Description / Route *',
                      hintText: 'e.g. Mumbai to Pune Return Trip',
                      prefixIcon: Icon(Icons.route_rounded),
                    ),
                    validator: (v) => v == null || v.trim().isEmpty
                        ? 'Trip route / description is required'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  if (vehicles.isNotEmpty) ...[
                    DropdownButtonFormField<String?>(
                      isExpanded: true,
                      initialValue: _selectedVehicleId,
                      decoration: const InputDecoration(
                        labelText: 'Select Fleet Vehicle (Optional)',
                        prefixIcon: Icon(Icons.local_shipping_outlined),
                      ),
                      items: [
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text(
                            'Custom / Unlisted Vehicle',
                            overflow: TextOverflow.ellipsis,
                          ),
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
                        setState(() {
                          _selectedVehicleId = vehId;
                          if (vehId != null) {
                            final match =
                                vehicles.firstWhere((v) => v.id == vehId);
                            _vehicleNumCtrl.text = match.vehicleNumber;
                            _vehicleType = match.vehicleType;
                          }
                        });
                      },
                    ),
                    const SizedBox(height: 12),
                  ],
                  TextFormField(
                    controller: _vehicleNumCtrl,
                    textCapitalization: TextCapitalization.characters,
                    decoration: const InputDecoration(
                      labelText: 'Vehicle Number *',
                      hintText: 'e.g. MH 02 CD 5678',
                      prefixIcon: Icon(Icons.confirmation_number_outlined),
                    ),
                    validator: (v) => v == null || v.trim().isEmpty
                        ? 'Vehicle number is required'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: _vehicleType,
                    decoration: const InputDecoration(
                      labelText: 'Vehicle Model / Type *',
                      prefixIcon: Icon(Icons.directions_car_filled_outlined),
                    ),
                    items: AppConstants.vehicleTypes
                        .map(
                          (t) => DropdownMenuItem(
                            value: t,
                            child: Text(t, overflow: TextOverflow.ellipsis),
                          ),
                        )
                        .toList(),
                    onChanged: (v) =>
                        setState(() => _vehicleType = v ?? _vehicleType),
                  ),
                  const SizedBox(height: 14),
                  const _SubgroupLabel('ODOMETER K.M. (OPTIONAL)'),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _startKmCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: 'Starting K.M.'),
                          onChanged: (_) => _syncOdometerToTotalKm(),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          controller: _closeKmCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: 'Closing K.M.'),
                          onChanged: (_) => _syncOdometerToTotalKm(),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // 4. Fare & Duty Breakdown
              _SectionCard(
                title: 'Fare & Duty Breakdown',
                subtitle: 'Select duty type and enter billing items',
                icon: Icons.payments_outlined,
                color: const Color(0xFF2563EB),
                children: [
                  Text(
                    'Select Duty Type',
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<String>(
                      showSelectedIcon: false,
                      segments: AppConstants.dutyTypes
                          .map((d) => ButtonSegment(value: d, label: Text(d)))
                          .toList(),
                      selected: {_dutyType},
                      onSelectionChanged: (sel) {
                        setState(() => _dutyType = sel.first);
                      },
                    ),
                  ),
                  const SizedBox(height: 16),

                  if (_dutyType == 'Local') ...[
                    const _SubgroupLabel('LOCAL BASE FARE'),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _localBaseCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Local Base (₹)',
                            ),
                            onChanged: rebuildListener,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: _totalKmCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Total KMs',
                            ),
                            onChanged: rebuildListener,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    const _SubgroupLabel('ALLOWANCES & TOLLS'),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _dailyAllowanceCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Daily Allowance',
                            ),
                            onChanged: rebuildListener,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: _tollTaxCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Toll & Taxes',
                            ),
                            onChanged: rebuildListener,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _withdrawalCtrl,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Office / Party Withdrawal (Optional)',
                      ),
                      onChanged: rebuildListener,
                    ),
                    const SizedBox(height: 14),
                    const _SubgroupLabel('EXTRA RUNNING & HOURS (OPTIONAL)'),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _extraKmCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Extra KMs',
                            ),
                            onChanged: rebuildListener,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: _perKmRateCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Extra KM Rate',
                            ),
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
                            controller: _extraHoursCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Extra Hours',
                            ),
                            onChanged: rebuildListener,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: _extraHourRateCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Extra Hr Rate',
                            ),
                            onChanged: rebuildListener,
                          ),
                        ),
                      ],
                    ),
                  ] else ...[
                    const _SubgroupLabel('DISTANCE & RATE'),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _totalKmCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Total Distance',
                            ),
                            onChanged: rebuildListener,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: _perKmRateCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Rate / KM (₹)',
                            ),
                            onChanged: rebuildListener,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    const _SubgroupLabel('ALLOWANCES & TOLLS'),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _dailyAllowanceCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Daily Allowance (DA)',
                            ),
                            onChanged: rebuildListener,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: _tollTaxCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Toll & Taxes',
                            ),
                            onChanged: rebuildListener,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _withdrawalCtrl,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Office / Party Withdrawal (Optional)',
                      ),
                      onChanged: rebuildListener,
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 14),

              // 5. Payment Status & Method
              _SectionCard(
                title: 'Payment Status',
                subtitle: 'Track collection status & method',
                icon: Icons.account_balance_wallet_outlined,
                color: AppColors.profit,
                children: [
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: _paymentStatus,
                    decoration: const InputDecoration(
                      labelText: 'Payment Status',
                      prefixIcon: Icon(Icons.verified_outlined),
                    ),
                    items: AppConstants.paymentStatuses
                        .map(
                          (s) => DropdownMenuItem(
                            value: s,
                            child: Text(s, overflow: TextOverflow.ellipsis),
                          ),
                        )
                        .toList(),
                    onChanged: (v) =>
                        setState(() => _paymentStatus = v ?? _paymentStatus),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: _paymentMethod,
                    decoration: const InputDecoration(
                      labelText: 'Payment Method',
                      prefixIcon: Icon(Icons.credit_card_rounded),
                    ),
                    items: AppConstants.paymentMethods
                        .map(
                          (m) => DropdownMenuItem(
                            value: m,
                            child: Text(m, overflow: TextOverflow.ellipsis),
                          ),
                        )
                        .toList(),
                    onChanged: (v) =>
                        setState(() => _paymentMethod = v ?? _paymentMethod),
                  ),
                ],
              ),
              const SizedBox(height: 18),

              // Total Amount Auto-calc Banner
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      const IconBadge(
                        icon: Icons.receipt_rounded,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 8,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  'TOTAL AMOUNT',
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.6,
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.profit.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: const Text(
                                    'Auto-calc',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.profit,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              Formatters.currency(_computedTotal),
                              style: theme.textTheme.headlineSmall?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),

              FilledButton.icon(
                onPressed: _saving ? null : _save,
                icon: _saving
                    ? const SizedBox(
                        height: 18,
                        width: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.picture_as_pdf_rounded),
                label: Text(
                  _saving
                      ? 'Saving & Generating PDF...'
                      : 'Generate & Save Invoice',
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final List<Widget> children;

  const _SectionCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                IconBadge(
                  icon: icon,
                  color: color,
                  size: 19,
                  padding: 9,
                  borderRadius: 11,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            ...children,
          ],
        ),
      ),
    );
  }
}

class _SubgroupLabel extends StatelessWidget {
  final String text;
  const _SubgroupLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: Theme.of(context).textTheme.labelSmall?.copyWith(
            fontWeight: FontWeight.w700,
            letterSpacing: 0.7,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
    );
  }
}

class _PickerField extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final VoidCallback onTap;

  const _PickerField({
    required this.label,
    required this.value,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon, size: 18),
          suffixIcon: const Icon(Icons.keyboard_arrow_down_rounded, size: 18),
          contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
        ),
        child: Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
        ),
      ),
    );
  }
}
