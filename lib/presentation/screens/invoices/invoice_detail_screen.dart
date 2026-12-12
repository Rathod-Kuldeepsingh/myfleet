import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:open_file/open_file.dart';
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/responsive.dart';
import '../../../domain/entities/invoice.dart';
import '../../providers/app_providers.dart';
import '../../providers/auth_provider.dart';
import '../../providers/fleet_providers.dart';
import '../../widgets/delete_confirmation_dialog.dart';
import '../../widgets/icon_badge.dart';
import '../../widgets/sync_badge.dart';
import 'invoice_form_screen.dart';
import 'pdf_preview_screen.dart';

class InvoiceDetailScreen extends ConsumerWidget {
  final Invoice invoice;
  const InvoiceDetailScreen({super.key, required this.invoice});

  Future<File> _ensurePdfFile(WidgetRef ref) async {
    final owner = ref.read(authProvider).user;
    try {
      final res = await ref.read(pdfServiceProvider).saveInvoicePdf(invoice, owner: owner);
      return File(res.path);
    } catch (_) {
      if (invoice.pdfPath != null && invoice.pdfPath!.isNotEmpty) {
        final f = File(invoice.pdfPath!);
        if (await f.exists()) return f;
      }
      rethrow;
    }
  }

  void _openInAppViewer(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => PdfPreviewScreen(invoice: invoice)),
    );
  }

  Future<String> _resolvePdfFolderPath(WidgetRef ref) async {
    final stored = invoice.pdfPath;
    if (stored != null && stored.isNotEmpty) {
      final parentPath = File(stored).parent.path;
      final isRelocatedIosContainer =
          stored.contains('/Containers/Data/Application/') &&
          !File(stored).existsSync();
      if (!isRelocatedIosContainer) {
        return parentPath;
      }
    }
    try {
      final dir = await ref.read(pdfServiceProvider).getPdfDirectory(invoice.userId);
      return dir.path;
    } catch (_) {
      if (stored != null && stored.isNotEmpty) {
        return File(stored).parent.path;
      }
      return 'Documents/quickbill_pdfs/${invoice.userId}';
    }
  }

  Future<void> _copyFolderPath(BuildContext context, String folderPath) async {
    try {
      await Clipboard.setData(ClipboardData(text: folderPath));
    } catch (_) {
      // Proceed to display the copy confirmation/path even if clipboard channel is mocked/unavailable
    }
    if (context.mounted) {
      ScaffoldMessenger.of(context)
        ..removeCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text('PDF folder path copied:\n$folderPath')),
        );
    }
  }

  Future<void> _openOrCopyPdfFolder(BuildContext context, WidgetRef ref) async {
    final folderPath = await _resolvePdfFolderPath(ref);
    try {
      final result = await OpenFile.open(folderPath);
      if (result.type == ResultType.done) return;
    } catch (_) {
      // Device/platform does not support opening app-private directory directly
    }
    if (context.mounted) {
      await _copyFolderPath(context, folderPath);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final duration = Formatters.durationHrMin(
      invoice.startDateTime,
      invoice.endDateTime,
    );
    final totalDays = Formatters.totalTripDays(
      invoice.startDateTime,
      invoice.endDateTime,
    );

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Invoice #${invoice.invoiceNumber}'),
            Text(
              invoice.customerName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Edit Invoice',
            icon: const Icon(Icons.edit_rounded),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => InvoiceFormScreen(existing: invoice)),
            ),
          ),
        ],
      ),
      body: ResponsiveConstrained(
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            context.horizontalPadding,
            12,
            context.horizontalPadding,
            28 + context.safePadding.bottom,
          ),
          children: [
            // Instant Invoice Sheet Preview Action Card
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const IconBadge(
                          icon: Icons.receipt_long_rounded,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                invoice.customerName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                '${invoice.dutyType.toUpperCase()} • ${Formatters.slashDate(invoice.invoiceDate)}',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        SyncBadge(state: invoice.syncStatus),
                      ],
                    ),
                    if (invoice.customerAddress.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Text('Address: ${invoice.customerAddress}'),
                    ],
                    if (invoice.bookedBy?.isNotEmpty == true)
                      Text('Booked By: ${invoice.bookedBy}'),
                    if (invoice.guestName?.isNotEmpty == true)
                      Text('Guest Name: ${invoice.guestName}'),
                    const Divider(height: 24),
                    if (invoice.tripDescription.isNotEmpty)
                      _detailRow('Route / Description', invoice.tripDescription),
                    _detailRow('Duty Type', invoice.dutyType),
                    _detailRow(
                      'Vehicle',
                      '${invoice.vehicleNumber} (${invoice.vehicleType})',
                    ),
                    _detailRow(
                      'Start',
                      '${Formatters.slashDate(invoice.startDateTime)} @ ${Formatters.time12(invoice.startDateTime)}',
                    ),
                    _detailRow(
                      'Close',
                      '${Formatters.slashDate(invoice.endDateTime)} @ ${Formatters.time12(invoice.endDateTime)}',
                    ),
                    _detailRow('Duration', '$duration ($totalDays Day${totalDays > 1 ? 's' : ''})'),
                    if (invoice.startingKm > 0 || invoice.closingKm > 0)
                      _detailRow(
                        'Odometer',
                        '${invoice.startingKm.toStringAsFixed(0)} - ${invoice.closingKm.toStringAsFixed(0)} km',
                      ),
                    if (invoice.dutyType == 'Local') ...[
                      _detailRow('Local Base', Formatters.currency(invoice.localBaseFare)),
                      _detailRow('Total KMs', '${invoice.totalKm.toStringAsFixed(0)} km'),
                      if (invoice.extraKm > 0)
                        _detailRow(
                          'Extra KMs',
                          '${invoice.extraKm.toStringAsFixed(0)} @ ${Formatters.currency(invoice.perKmRate)}',
                        ),
                      if (invoice.extraHours > 0)
                        _detailRow(
                          'Extra Hours',
                          '${invoice.extraHours.toStringAsFixed(0)} @ ${Formatters.currency(invoice.extraHourRate)}',
                        ),
                    ] else ...[
                      _detailRow('Total Distance', '${invoice.totalKm.toStringAsFixed(0)} km'),
                      _detailRow('Rate / KM', Formatters.currency(invoice.perKmRate)),
                    ],
                    if (invoice.dailyAllowance > 0)
                      _detailRow('Daily Allowance (DA)', Formatters.currency(invoice.dailyAllowance)),
                    if (invoice.tollAndTax > 0)
                      _detailRow('Toll & Taxes', Formatters.currency(invoice.tollAndTax)),
                    if (invoice.officeWithdrawal > 0)
                      _detailRow(
                        'Office / Party Withdrawal',
                        '- ${Formatters.currency(invoice.officeWithdrawal)}',
                      ),
                    const Divider(height: 20),
                    _detailRow('Payment Status', invoice.paymentStatus),
                    _detailRow('Payment Method', invoice.paymentMethod),
                    _detailRow(
                      'Total Due Amount',
                      Formatters.currency(invoice.totalAmount),
                      bold: true,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'In Words: ${Formatters.amountInWords(invoice.totalAmount)}',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              clipBehavior: Clip.antiAlias,
              child: ListTile(
                onTap: () => _openOrCopyPdfFolder(context, ref),
                leading: const IconBadge(
                  icon: Icons.folder_rounded,
                  color: AppColors.warning,
                ),
                title: const Text(
                  'Local PDF Storage',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  '${invoice.pdfPath ?? 'Generated on demand in app documents directory'}\nTap to open folder or copy path',
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
                isThreeLine: true,
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (invoice.pdfSizeBytes > 0)
                      Text(
                        Formatters.bytes(invoice.pdfSizeBytes),
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    IconButton(
                      tooltip: 'Copy Folder Path',
                      icon: const Icon(Icons.copy_rounded, size: 18),
                      onPressed: () async {
                        final path = await _resolvePdfFolderPath(ref);
                        if (context.mounted) {
                          await _copyFolderPath(context, path);
                        }
                      },
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () => _openInAppViewer(context),
                    icon: const Icon(Icons.picture_as_pdf_rounded),
                    label: const Text('View Invoice PDF'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Builder(
                    builder: (btnCtx) => OutlinedButton.icon(
                      onPressed: () async {
                        final origin = btnCtx.sharePositionOrigin;
                        final file = await _ensurePdfFile(ref);
                        await Share.shareXFiles(
                          [XFile(file.path)],
                          subject: 'Invoice #${invoice.invoiceNumber}',
                          sharePositionOrigin: origin,
                        );
                      },
                      icon: const Icon(Icons.share_rounded),
                      label: const Text('Share PDF'),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Builder(
              builder: (btnCtx) => OutlinedButton.icon(
                onPressed: () async {
                  final origin = btnCtx.sharePositionOrigin;
                  final file = await _ensurePdfFile(ref);
                  final bytes = await file.readAsBytes();
                  await Printing.sharePdf(
                    bytes: bytes,
                    filename: 'Invoice_${invoice.invoiceNumber}.pdf',
                    bounds: origin,
                  );
                },
                icon: const Icon(Icons.download_rounded),
                label: const Text('Download / Export PDF'),
              ),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.expense,
                side: BorderSide(
                  color: AppColors.expense.withValues(alpha: 0.45),
                ),
              ),
              onPressed: () async {
                final user = ref.read(authProvider).user;
                if (user == null) return;
                final confirmed = await showDeleteInvoiceDialog(context, invoice);
                if (!confirmed || !context.mounted) return;
                await ref
                    .read(invoicesProvider.notifier)
                    .deleteInvoice(user.id, invoice.id);
                if (context.mounted) {
                  ScaffoldMessenger.of(context)
                    ..removeCurrentSnackBar()
                    ..showSnackBar(
                      SnackBar(
                        content: Text(
                          'Invoice #${invoice.invoiceNumber} deleted from device & cloud.',
                        ),
                      ),
                    );
                  Navigator.of(context).pop();
                }
              },
              icon: const Icon(Icons.delete_outline_rounded),
              label: const Text('Delete Invoice'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _detailRow(String label, String value, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: Colors.grey)),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: TextStyle(
                fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
                fontSize: bold ? 16 : 14,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
