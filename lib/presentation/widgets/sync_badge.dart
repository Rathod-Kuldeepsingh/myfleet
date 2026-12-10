import 'package:flutter/material.dart';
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
        color = const Color(0xFF059669);
        icon = Icons.cloud_done_outlined;
        break;
      case SyncState.syncing:
        color = const Color(0xFF2563EB);
        icon = Icons.sync;
        break;
      case SyncState.failed:
        color = const Color(0xFFDC2626);
        icon = Icons.cloud_off_outlined;
        break;
      case SyncState.pending:
        color = const Color(0xFFD97706);
        icon = Icons.cloud_upload_outlined;
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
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
