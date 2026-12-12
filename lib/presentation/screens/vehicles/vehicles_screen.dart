import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/responsive.dart';
import '../../providers/auth_provider.dart';
import '../../providers/fleet_providers.dart';
import '../../widgets/app_dialogs.dart';
import '../../widgets/empty_state_widget.dart';
import '../../widgets/icon_badge.dart';
import '../../widgets/sync_badge.dart';
import 'vehicle_detail_screen.dart';
import 'vehicle_form_screen.dart';

class VehiclesScreen extends ConsumerWidget {
  const VehiclesScreen({super.key});

  IconData _vehicleIcon(String type) {
    switch (type.toLowerCase()) {
      case 'tempo traveller':
      case 'mini bus':
      case 'luxury coach':
        return Icons.airport_shuttle_rounded;
      case 'truck / cargo':
        return Icons.local_shipping_rounded;
      default:
        return Icons.directions_car_rounded;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final vehiclesAsync = ref.watch(vehiclesProvider);
    final user = ref.watch(authProvider).user;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Fleet Vehicles'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: IconButton.filledTonal(
              tooltip: 'Add Vehicle',
              icon: const Icon(Icons.add_rounded),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const VehicleFormScreen()),
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'vehicles_fab',
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const VehicleFormScreen()),
        ),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add Vehicle'),
      ),
      body: vehiclesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('Error: $err')),
        data: (vehicles) {
          if (vehicles.isEmpty) {
            return EmptyStateWidget(
              icon: Icons.directions_car_outlined,
              title: 'No Vehicles Registered',
              message: 'Add your fleet vehicles to track trips, invoices, expenses, and vehicle-wise net profit.',
              actionLabel: 'Add First Vehicle',
              onAction: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const VehicleFormScreen()),
              ),
            );
          }

          return ResponsiveConstrained(
            child: ListView.separated(
              padding: EdgeInsets.fromLTRB(
                context.horizontalPadding,
                12,
                context.horizontalPadding,
                88 + context.safePadding.bottom,
              ),
              itemCount: vehicles.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
              final v = vehicles[index];
              return Card(
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => VehicleDetailScreen(vehicle: v)),
                  ),
                  leading: IconBadge(
                    icon: _vehicleIcon(v.vehicleType),
                    color: AppColors.primary,
                  ),
                  title: Text(
                    '${v.vehicleNumber} • ${v.vehicleName}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 2),
                      Text(
                        '${v.vehicleType}${v.model.isNotEmpty ? ' • ${v.model}' : ''}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Builder(
                            builder: (context) {
                              final lower = v.status.toLowerCase();
                              final statusColor = lower == 'active'
                                  ? AppColors.profit
                                  : (lower == 'maintenance'
                                      ? AppColors.warning
                                      : AppColors.info);
                              return Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: statusColor.withValues(alpha: 0.11),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: statusColor.withValues(alpha: 0.25),
                                  ),
                                ),
                                child: Text(
                                  v.status,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: statusColor,
                                  ),
                                ),
                              );
                            },
                          ),
                          SyncBadge(state: v.syncStatus),
                        ],
                      ),
                    ],
                  ),
                  trailing: PopupMenuButton<String>(
                    onSelected: (action) async {
                      if (action == 'edit') {
                        await Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => VehicleFormScreen(existing: v),
                          ),
                        );
                      } else if (action == 'delete' && user != null) {
                        final confirm = await showDeleteVehicleDialog(context, v);
                        if (confirm) {
                          await ref
                              .read(vehiclesProvider.notifier)
                              .deleteVehicle(user.id, v.id);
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
                ),
              );
            },
            ),
          );
        },
      ),
    );
  }
}
