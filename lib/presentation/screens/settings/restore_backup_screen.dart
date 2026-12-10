import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/responsive.dart';
import '../../providers/fleet_providers.dart';

class RestoreBackupScreen extends ConsumerStatefulWidget {
  const RestoreBackupScreen({super.key});

  @override
  ConsumerState<RestoreBackupScreen> createState() => _RestoreBackupScreenState();
}

class _RestoreBackupScreenState extends ConsumerState<RestoreBackupScreen> {
  String? _selectedMonthKey;
  String? _selectedVehicleId;
  bool _overwriteConflicts = false;

  @override
  Widget build(BuildContext context) {
    final progress = ref.watch(restoreControllerProvider);
    final vehicles = ref.watch(vehiclesProvider).valueOrNull ?? [];

    // Generate last 12 months for selective restore
    final now = DateTime.now();
    final months = List.generate(12, (idx) {
      final dt = DateTime(now.year, now.month - idx, 1);
      return (key: Formatters.monthKey(dt), label: Formatters.monthLabel(dt));
    });

    return Scaffold(
      appBar: AppBar(title: const Text('Restore Cloud Backup')),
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
                    'Multi-Device Recovery',
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Download vehicles, invoices, expenses, individual PDFs, and archived ZIP PDFs into local SQLite and app documents storage.',
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          DropdownButtonFormField<String?>(
            isExpanded: true,
            initialValue: _selectedMonthKey,
            decoration: const InputDecoration(
              labelText: 'Selective Month Filter (Optional)',
              prefixIcon: Icon(Icons.calendar_month_rounded),
            ),
            items: [
              const DropdownMenuItem<String?>(
                value: null,
                child: Text('All Months', overflow: TextOverflow.ellipsis),
              ),
              ...months.map(
                (m) => DropdownMenuItem<String?>(
                  value: m.key,
                  child: Text(m.label, overflow: TextOverflow.ellipsis),
                ),
              ),
            ],
            onChanged: (v) => setState(() => _selectedMonthKey = v),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String?>(
            isExpanded: true,
            initialValue: _selectedVehicleId,
            decoration: const InputDecoration(
              labelText: 'Selective Vehicle Filter (Optional)',
              prefixIcon: Icon(Icons.local_shipping_outlined),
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
            onChanged: (v) => setState(() => _selectedVehicleId = v),
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Overwrite Newer Local Conflicts'),
            subtitle: const Text(
              'When off, existing newer local SQLite records are preserved.',
            ),
            value: _overwriteConflicts,
            onChanged: (val) => setState(() => _overwriteConflicts = val),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: progress.isRunning
                ? null
                : () => ref.read(restoreControllerProvider.notifier).startRestore(
                      monthKey: _selectedMonthKey,
                      vehicleId: _selectedVehicleId,
                      overwriteConflicts: _overwriteConflicts,
                    ),
            icon: const Icon(Icons.cloud_download_outlined),
            label: Text(progress.isRunning ? 'Restoring...' : 'Start Restore'),
          ),
          const SizedBox(height: 18),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Status: ${progress.stage}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  LinearProgressIndicator(
                    value: progress.isRunning ? progress.fraction : (progress.isComplete ? 1.0 : 0.0),
                  ),
                  const SizedBox(height: 10),
                  Text(progress.message),
                  const SizedBox(height: 10),
                  Text(
                    'Vehicles: ${progress.restoredVehicles}  •  Invoices: ${progress.restoredInvoices}  •  Expenses: ${progress.restoredExpenses}  •  PDFs: ${progress.restoredPdfs}',
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
        ],
        ),
      ),
    );
  }
}
