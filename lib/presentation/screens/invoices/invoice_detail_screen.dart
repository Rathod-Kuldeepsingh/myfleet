import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import '../../../core/utils/formatters.dart';
import '../../../domain/entities/invoice.dart';
import '../../providers/app_providers.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/sync_badge.dart';
import 'invoice_form_screen.dart';
import 'pdf_preview_screen.dart';

class InvoiceDetailScreen extends ConsumerWidget {
  final Invoice invoice;
  const InvoiceDetailScreen({super.key, required this.invoice});

  Future<File> _ensurePdfFile(WidgetRef ref) async {
    if (invoice.pdfPath != null && invoice.pdfPath!.isNotEmpty) {
      final f = File(invoice.pdfPath!);
      if (await f.exists()) return f;
    }
    final owner = ref.read(authProvider).user;
    final res = await ref.read(pdfServiceProvider).saveInvoicePdf(invoice, owner: owner);
    return File(res.path);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(
        title: Text(invoice.invoiceNumber),
        actions: [
          IconButton(
            tooltip: 'Edit Invoice',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => InvoiceFormScreen(existing: invoice)),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        invoice.customerName,
                        style: Theme.of(context)
                            .textTheme
                            .titleLarge
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      SyncBadge(state: invoice.syncStatus),
                    ],
                  ),
                  if (invoice.customerAddress.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(invoice.customerAddress),
                  ],
                  if (invoice.guestName != null) ...[
                    const SizedBox(height: 4),
                    Text('Guest: ${invoice.guestName}'),
                  ],
                  const Divider(height: 24),
                  _detailRow('Invoice Date', Formatters.date(invoice.invoiceDate)),
                  _detailRow('Vehicle', '${invoice.vehicleNumber} (${invoice.vehicleType})'),
                  _detailRow('Trip Start', Formatters.dateTime(invoice.startDateTime)),
                  _detailRow('Trip End', Formatters.dateTime(invoice.endDateTime)),
                  _detailRow('Total KM', '${invoice.totalKm} km (Extra: ${invoice.extraKm} km)'),
                  _detailRow('Per KM Rate', Formatters.currency(invoice.perKmRate)),
                  _detailRow('Per Hour Rate', Formatters.currency(invoice.perHourRate)),
                  _detailRow('Toll & Tax', Formatters.currency(invoice.tollAndTax)),
                  _detailRow('Additional', Formatters.currency(invoice.additionalCharges)),
                  const Divider(height: 20),
                  _detailRow('Payment Status', invoice.paymentStatus),
                  _detailRow('Payment Method', invoice.paymentMethod),
                  _detailRow(
                    'Total Amount',
                    Formatters.currency(invoice.totalAmount),
                    bold: true,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              leading: const Icon(Icons.folder_outlined),
              title: const Text('Local PDF Storage'),
              subtitle: Text(
                invoice.pdfPath ?? 'Generated on demand in app documents directory',
              ),
              trailing: invoice.pdfSizeBytes > 0
                  ? Text(Formatters.bytes(invoice.pdfSizeBytes))
                  : null,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => PdfPreviewScreen(invoice: invoice),
                    ),
                  ),
                  icon: const Icon(Icons.visibility_outlined),
                  label: const Text('Preview PDF'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () async {
                    final file = await _ensurePdfFile(ref);
                    await Share.shareXFiles(
                      [XFile(file.path)],
                      subject: 'Invoice ${invoice.invoiceNumber}',
                    );
                  },
                  icon: const Icon(Icons.share_outlined),
                  label: const Text('Share PDF'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () async {
              final file = await _ensurePdfFile(ref);
              final bytes = await file.readAsBytes();
              await Printing.sharePdf(
                bytes: bytes,
                filename: '${invoice.invoiceNumber}.pdf',
              );
            },
            icon: const Icon(Icons.download_outlined),
            label: const Text('Download / Export PDF'),
          ),
        ],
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
                fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
                fontSize: bold ? 16 : 14,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
