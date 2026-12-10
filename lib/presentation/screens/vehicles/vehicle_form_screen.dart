import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/responsive.dart';
import '../../../domain/entities/vehicle.dart';
import '../../providers/auth_provider.dart';
import '../../providers/fleet_providers.dart';

class VehicleFormScreen extends ConsumerStatefulWidget {
  final Vehicle? existing;
  const VehicleFormScreen({super.key, this.existing});

  @override
  ConsumerState<VehicleFormScreen> createState() => _VehicleFormScreenState();
}

class _VehicleFormScreenState extends ConsumerState<VehicleFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _numberCtrl;
  late TextEditingController _nameCtrl;
  late TextEditingController _modelCtrl;
  late TextEditingController _insuranceCtrl;
  late String _vehicleType;
  late String _status;
  DateTime? _regDate;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _numberCtrl = TextEditingController(text: e?.vehicleNumber ?? '');
    _nameCtrl = TextEditingController(text: e?.vehicleName ?? '');
    _modelCtrl = TextEditingController(text: e?.model ?? '');
    _insuranceCtrl = TextEditingController(text: e?.insuranceDetails ?? '');
    _vehicleType = e?.vehicleType ?? AppConstants.vehicleTypes.first;
    _status = e?.status ?? AppConstants.vehicleStatuses.first;
    _regDate = e?.registrationDate;
  }

  @override
  void dispose() {
    _numberCtrl.dispose();
    _nameCtrl.dispose();
    _modelCtrl.dispose();
    _insuranceCtrl.dispose();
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
      final vehicle = Vehicle(
        id: existing?.id ?? const Uuid().v4(),
        userId: user.id,
        vehicleNumber: _numberCtrl.text.trim().toUpperCase(),
        vehicleName: _nameCtrl.text.trim(),
        vehicleType: _vehicleType,
        model: _modelCtrl.text.trim(),
        registrationDate: _regDate,
        insuranceDetails:
            _insuranceCtrl.text.trim().isEmpty ? null : _insuranceCtrl.text.trim(),
        status: _status,
        syncStatus: SyncState.pending,
        createdAt: existing?.createdAt ?? now,
        updatedAt: now,
      );
      await ref.read(vehiclesProvider.notifier).saveVehicle(vehicle);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to save vehicle: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.existing == null ? 'Add Vehicle' : 'Edit Vehicle'),
      ),
      body: ResponsiveConstrained(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            context.horizontalPadding,
            context.hp(0.02, min: 16, max: 24),
            context.horizontalPadding,
            24 + context.keyboardInset,
          ),
          child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _numberCtrl,
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(
                  labelText: 'Vehicle Number * (e.g. MH12AB1234)',
                  prefixIcon: Icon(Icons.pin_outlined),
                ),
                validator: (v) => v == null || v.trim().isEmpty
                    ? 'Vehicle number is required'
                    : null,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Vehicle Name * (e.g. Innova Crysta)',
                  prefixIcon: Icon(Icons.directions_car_outlined),
                ),
                validator: (v) =>
                    v == null || v.trim().isEmpty ? 'Vehicle name is required' : null,
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: _vehicleType,
                decoration: const InputDecoration(
                  labelText: 'Vehicle Type',
                  prefixIcon: Icon(Icons.category_outlined),
                ),
                items: AppConstants.vehicleTypes
                    .map(
                      (t) => DropdownMenuItem(
                        value: t,
                        child: Text(t, overflow: TextOverflow.ellipsis),
                      ),
                    )
                    .toList(),
                onChanged: (v) => setState(() => _vehicleType = v ?? _vehicleType),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _modelCtrl,
                decoration: const InputDecoration(
                  labelText: 'Model / Year (e.g. 2024 ZX)',
                  prefixIcon: Icon(Icons.calendar_view_day_outlined),
                ),
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: _status,
                decoration: const InputDecoration(
                  labelText: 'Vehicle Status',
                  prefixIcon: Icon(Icons.verified_outlined),
                ),
                items: AppConstants.vehicleStatuses
                    .map(
                      (s) => DropdownMenuItem(
                        value: s,
                        child: Text(s, overflow: TextOverflow.ellipsis),
                      ),
                    )
                    .toList(),
                onChanged: (v) => setState(() => _status = v ?? _status),
              ),
              const SizedBox(height: 14),
              InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _regDate ?? DateTime.now(),
                    firstDate: DateTime(1995),
                    lastDate: DateTime.now().add(const Duration(days: 365)),
                  );
                  if (picked != null) setState(() => _regDate = picked);
                },
                child: InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'Registration Date',
                    prefixIcon: Icon(Icons.calendar_today_rounded),
                    suffixIcon: Icon(Icons.edit_calendar_rounded, size: 20),
                  ),
                  child: Text(
                    _regDate != null ? Formatters.date(_regDate!) : 'Tap to select',
                  ),
                ),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _insuranceCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Insurance Details (Policy No / Expiry)',
                  prefixIcon: Icon(Icons.verified_user_outlined),
                ),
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
                    : const Text('Save Vehicle'),
              ),
            ],
          ),
        ),
        ),
      ),
    );
  }
}
