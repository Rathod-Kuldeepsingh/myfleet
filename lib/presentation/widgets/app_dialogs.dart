import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../domain/entities/expense.dart';
import '../../domain/entities/invoice.dart';
import '../../domain/entities/vehicle.dart';

/// Unified Material 3 styled confirmation & input dialogs across QuickBill.
class _StyledAlertDialog extends StatelessWidget {
  final IconData icon;
  final Color accentColor;
  final String title;
  final Widget? body;
  final String cancelLabel;
  final String confirmLabel;
  final IconData? confirmIcon;
  final VoidCallback onCancel;
  final VoidCallback onConfirm;

  const _StyledAlertDialog({
    required this.icon,
    required this.accentColor,
    required this.title,
    this.body,
    this.cancelLabel = 'Cancel',
    required this.confirmLabel,
    this.confirmIcon,
    required this.onCancel,
    required this.onConfirm,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isLight = theme.brightness == Brightness.light;
    final dialogBg = isLight ? AppColors.lightSurface : AppColors.darkSurface;
    final borderColor =
        isLight ? const Color(0xFFDFDFC2) : const Color(0xFF3D3E36);

    return AlertDialog(
      backgroundColor: dialogBg,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: borderColor),
      ),
      iconPadding: const EdgeInsets.only(top: 24, bottom: 6),
      icon: Container(
        width: 56,
        height: 56,
        decoration: BoxDecoration(
          color: accentColor.withValues(alpha: 0.14),
          shape: BoxShape.circle,
          border: Border.all(
            color: accentColor.withValues(alpha: 0.35),
            width: 1.2,
          ),
        ),
        child: Icon(icon, color: accentColor, size: 28),
      ),
      title: Text(
        title,
        textAlign: TextAlign.center,
        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 19),
      ),
      content: body,
      actionsPadding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
      actions: [
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: onCancel,
                child: Text(
                  cancelLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: confirmIcon != null
                  ? FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: accentColor,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 14,
                        ),
                      ),
                      onPressed: onConfirm,
                      icon: Icon(confirmIcon, size: 18),
                      label: Text(
                        confirmLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    )
                  : FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: accentColor,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 14,
                        ),
                      ),
                      onPressed: onConfirm,
                      child: Text(
                        confirmLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
            ),
          ],
        ),
      ],
    );
  }
}

Widget _summaryCard(
  BuildContext context, {
  required String heading,
  required String leftMeta,
  String? rightValue,
  Color rightColor = AppColors.expense,
}) {
  final theme = Theme.of(context);
  return Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: theme.colorScheme.outlineVariant),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          heading,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
        ),
        const SizedBox(height: 4),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                leftMeta,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            if (rightValue != null) ...[
              const SizedBox(width: 8),
              Text(
                rightValue,
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: rightColor,
                ),
              ),
            ],
          ],
        ),
      ],
    ),
  );
}

Future<bool> showDeleteInvoiceDialog(
  BuildContext context,
  Invoice invoice,
) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => _StyledAlertDialog(
      icon: Icons.delete_forever_rounded,
      accentColor: AppColors.expense,
      title: 'Delete Invoice #${invoice.invoiceNumber}?',
      confirmLabel: 'Delete',
      confirmIcon: Icons.delete_outline_rounded,
      onCancel: () => Navigator.of(ctx).pop(false),
      onConfirm: () => Navigator.of(ctx).pop(true),
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _summaryCard(
            ctx,
            heading: invoice.customerName,
            leftMeta:
                '${invoice.vehicleNumber} • ${Formatters.slashDate(invoice.invoiceDate)}',
            rightValue: Formatters.currency(invoice.totalAmount),
          ),
          const SizedBox(height: 12),
          Text(
            'This permanently removes the invoice, its local PDF file on this device, and its cloud backup copy. This action cannot be undone.',
            textAlign: TextAlign.center,
            style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                  color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                  height: 1.4,
                ),
          ),
        ],
      ),
    ),
  );
  return result == true;
}

Future<bool> showDeleteVehicleDialog(
  BuildContext context,
  Vehicle vehicle,
) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => _StyledAlertDialog(
      icon: Icons.directions_car_rounded,
      accentColor: AppColors.expense,
      title: 'Delete Vehicle?',
      confirmLabel: 'Delete',
      confirmIcon: Icons.delete_outline_rounded,
      onCancel: () => Navigator.of(ctx).pop(false),
      onConfirm: () => Navigator.of(ctx).pop(true),
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _summaryCard(
            ctx,
            heading: vehicle.vehicleNumber,
            leftMeta: '${vehicle.vehicleName} • ${vehicle.vehicleType}',
            rightValue: vehicle.status,
            rightColor: AppColors.primary,
          ),
          const SizedBox(height: 12),
          Text(
            'Remove this vehicle from your active fleet and sync the change to cloud backup?',
            textAlign: TextAlign.center,
            style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                  color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                  height: 1.4,
                ),
          ),
        ],
      ),
    ),
  );
  return result == true;
}

Future<bool> showDeleteExpenseDialog(
  BuildContext context,
  Expense expense,
) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => _StyledAlertDialog(
      icon: Icons.receipt_long_rounded,
      accentColor: AppColors.expense,
      title: 'Delete Expense?',
      confirmLabel: 'Delete',
      confirmIcon: Icons.delete_outline_rounded,
      onCancel: () => Navigator.of(ctx).pop(false),
      onConfirm: () => Navigator.of(ctx).pop(true),
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _summaryCard(
            ctx,
            heading: expense.category,
            leftMeta:
                '${expense.vehicleNumber ?? 'Fleet General'} • ${Formatters.slashDate(expense.expenseDate)}',
            rightValue: Formatters.currency(expense.amount),
          ),
          const SizedBox(height: 12),
          Text(
            'This removes the expense record locally and queues deletion from cloud backup.',
            textAlign: TextAlign.center,
            style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                  color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                  height: 1.4,
                ),
          ),
        ],
      ),
    ),
  );
  return result == true;
}

Future<bool> showLogoutConfirmDialog(BuildContext context) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => _StyledAlertDialog(
      icon: Icons.logout_rounded,
      accentColor: AppColors.expense,
      title: 'Logout Account?',
      confirmLabel: 'Logout',
      confirmIcon: Icons.logout_rounded,
      onCancel: () => Navigator.of(ctx).pop(false),
      onConfirm: () => Navigator.of(ctx).pop(true),
      body: Text(
        'Your local SQLite records and PDFs will remain safely stored on this device for this account.',
        textAlign: TextAlign.center,
        style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
              color: Theme.of(ctx).colorScheme.onSurfaceVariant,
              height: 1.4,
            ),
      ),
    ),
  );
  return result == true;
}

Future<int?> showQuotaConfigDialog(
  BuildContext context, {
  required int initialMb,
}) async {
  final ctrl = TextEditingController(text: '$initialMb');
  final result = await showDialog<int>(
    context: context,
    builder: (ctx) => _StyledAlertDialog(
      icon: Icons.tune_rounded,
      accentColor: AppColors.primary,
      title: 'Cloud Storage Quota',
      confirmLabel: 'Save',
      confirmIcon: Icons.check_rounded,
      onCancel: () => Navigator.of(ctx).pop(),
      onConfirm: () {
        final val = int.tryParse(ctrl.text.trim());
        if (val != null && val >= 50) {
          Navigator.of(ctx).pop(val);
        }
      },
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Adjust the quota limit (minimum 50 MB) to match your Supabase storage plan.',
            textAlign: TextAlign.center,
            style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                  color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                  height: 1.4,
                ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: ctrl,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Cloud Quota (MB)',
              prefixIcon: Icon(Icons.cloud_outlined),
            ),
          ),
        ],
      ),
    ),
  );
  ctrl.dispose();
  return result;
}

Future<bool> showReclaimCloudSpaceDialog(
  BuildContext context, {
  required String savePath,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => _StyledAlertDialog(
      icon: Icons.cloud_done_rounded,
      accentColor: AppColors.warning,
      title: 'Archive Verified & Saved',
      cancelLabel: 'Keep PDFs',
      confirmLabel: 'Reclaim Space',
      confirmIcon: Icons.cleaning_services_rounded,
      onCancel: () => Navigator.of(ctx).pop(false),
      onConfirm: () => Navigator.of(ctx).pop(true),
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _summaryCard(
            ctx,
            heading: 'Saved Archive Location',
            leftMeta: savePath,
          ),
          const SizedBox(height: 12),
          Text(
            'Remove original archived cloud PDFs to free cloud quota? Your local PDFs will never be deleted.',
            textAlign: TextAlign.center,
            style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                  color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                  height: 1.4,
                ),
          ),
        ],
      ),
    ),
  );
  return result == true;
}

Future<bool> showClearBackupHistoryDialog(
  BuildContext context, {
  required int count,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => _StyledAlertDialog(
      icon: Icons.delete_sweep_rounded,
      accentColor: AppColors.expense,
      title: 'Clear Backup History?',
      confirmLabel: 'Clear All',
      confirmIcon: Icons.delete_outline_rounded,
      onCancel: () => Navigator.of(ctx).pop(false),
      onConfirm: () => Navigator.of(ctx).pop(true),
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _summaryCard(
            ctx,
            heading: '$count Sync Log Entry${count == 1 ? '' : ' Entries'}',
            leftMeta: 'Local sync & backup log history',
          ),
          const SizedBox(height: 12),
          Text(
            'This clears the backup log list from this device only. Your invoices, vehicles, expenses, and PDFs are not affected.',
            textAlign: TextAlign.center,
            style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                  color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                  height: 1.4,
                ),
          ),
        ],
      ),
    ),
  );
  return result == true;
}

/// Compact, uniformly spaced PopupMenuItem used across Vehicles, Invoices,
/// Expenses, and PDF Preview menus.
PopupMenuItem<String> appPopupMenuItem({
  required String value,
  required IconData icon,
  required String label,
  Color? color,
}) {
  return PopupMenuItem<String>(
    value: value,
    height: 44,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 10),
        Text(
          label,
          style: TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 14,
            color: color,
          ),
        ),
      ],
    ),
  );
}
