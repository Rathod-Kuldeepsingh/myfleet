import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../domain/entities/vehicle.dart';

class SyncBadge extends StatelessWidget {
  final SyncState state;

  const SyncBadge({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    Color color;
    IconData icon;
    switch (state) {
      case SyncState.synced:
        color = AppColors.profit;
        icon = Icons.cloud_done_rounded;
        break;
      case SyncState.syncing:
        color = AppColors.charcoal;
        icon = Icons.sync_rounded;
        break;
      case SyncState.failed:
        color = AppColors.expense;
        icon = Icons.cloud_off_rounded;
        break;
      case SyncState.pending:
        color = AppColors.warning;
        icon = Icons.cloud_upload_rounded;
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          Text(
            state.label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
