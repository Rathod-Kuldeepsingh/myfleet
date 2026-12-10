import 'dart:io';
import 'dart:typed_data';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../../core/constants/app_constants.dart';
import '../../core/utils/formatters.dart';
import '../../domain/entities/invoice.dart';
import '../../domain/entities/user_profile.dart';

class PdfService {
  Future<Directory> getPdfDirectory(String userId) async {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(docs.path, AppConstants.pdfFolderName, userId));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<Directory> getArchiveDirectory(String userId) async {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(docs.path, AppConstants.archiveFolderName, userId));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<Uint8List> buildInvoicePdfBytes(
    Invoice invoice, {
    UserProfile? owner,
  }) async {
    final doc = pw.Document();
    final durationHours = invoice.endDateTime
        .difference(invoice.startDateTime)
        .inMinutes /
        60.0;
    final kmFare = (invoice.totalKm + invoice.extraKm) * invoice.perKmRate;
    final hourFare =
        (durationHours > 0 ? durationHours : 0) * invoice.perHourRate;

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        build: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            // Header
            pw.Container(
              padding: const pw.EdgeInsets.all(16),
              decoration: pw.BoxDecoration(
                color: PdfColor.fromHex('#0F4C81'),
                borderRadius: pw.BorderRadius.circular(8),
              ),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        owner?.companyName?.isNotEmpty == true
                            ? owner!.companyName!
                            : AppConstants.appName,
                        style: pw.TextStyle(
                          color: PdfColors.white,
                          fontSize: 20,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      pw.SizedBox(height: 4),
                      pw.Text(
                        owner?.fullName ?? 'Fleet & Travel Services',
                        style: const pw.TextStyle(
                          color: PdfColors.white,
                          fontSize: 11,
                        ),
                      ),
                      if (owner?.phone?.isNotEmpty == true)
                        pw.Text(
                          'Phone: ${owner!.phone}',
                          style: const pw.TextStyle(
                            color: PdfColors.white,
                            fontSize: 10,
                          ),
                        ),
                    ],
                  ),
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      pw.Text(
                        'INVOICE',
                        style: pw.TextStyle(
                          color: PdfColors.white,
                          fontSize: 18,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      pw.SizedBox(height: 4),
                      pw.Text(
                        invoice.invoiceNumber,
                        style: const pw.TextStyle(
                          color: PdfColors.white,
                          fontSize: 11,
                        ),
                      ),
                      pw.Text(
                        'Date: ${Formatters.date(invoice.invoiceDate)}',
                        style: const pw.TextStyle(
                          color: PdfColors.white,
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            pw.SizedBox(height: 18),

            // Customer & Vehicle details
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Expanded(
                  child: _infoBox(
                    'Billed To',
                    [
                      invoice.customerName,
                      if (invoice.customerAddress.isNotEmpty)
                        invoice.customerAddress,
                      if (invoice.guestName?.isNotEmpty == true)
                        'Guest: ${invoice.guestName}',
                    ],
                  ),
                ),
                pw.SizedBox(width: 14),
                pw.Expanded(
                  child: _infoBox(
                    'Trip & Vehicle',
                    [
                      'Vehicle: ${invoice.vehicleNumber} (${invoice.vehicleType})',
                      'Start: ${Formatters.dateTime(invoice.startDateTime)}',
                      'End: ${Formatters.dateTime(invoice.endDateTime)}',
                    ],
                  ),
                ),
              ],
            ),
            pw.SizedBox(height: 18),

            // Billing Table
            pw.TableHelper.fromTextArray(
              headerDecoration: pw.BoxDecoration(
                color: PdfColor.fromHex('#EFF6FF'),
              ),
              headerStyle: pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                fontSize: 10,
              ),
              cellStyle: const pw.TextStyle(fontSize: 10),
              cellAlignment: pw.Alignment.centerLeft,
              headers: const ['Charge Description', 'Quantity / Rate', 'Amount'],
              data: [
                [
                  'Distance Fare (${invoice.totalKm.toStringAsFixed(1)} km + ${invoice.extraKm.toStringAsFixed(1)} extra km)',
                  'Rs. ${invoice.perKmRate.toStringAsFixed(2)} / km',
                  'Rs. ${kmFare.toStringAsFixed(2)}',
                ],
                if (invoice.perHourRate > 0)
                  [
                    'Hourly Usage (${durationHours.toStringAsFixed(1)} hrs)',
                    'Rs. ${invoice.perHourRate.toStringAsFixed(2)} / hr',
                    'Rs. ${hourFare.toStringAsFixed(2)}',
                  ],
                if (invoice.tollAndTax > 0)
                  [
                    'Toll, Parking & State Tax',
                    '-',
                    'Rs. ${invoice.tollAndTax.toStringAsFixed(2)}',
                  ],
                if (invoice.additionalCharges > 0)
                  [
                    'Additional / Driver Allowance',
                    '-',
                    'Rs. ${invoice.additionalCharges.toStringAsFixed(2)}',
                  ],
              ],
            ),
            pw.SizedBox(height: 16),

            // Summary Footer
            pw.Align(
              alignment: pw.Alignment.centerRight,
              child: pw.Container(
                width: 220,
                padding: const pw.EdgeInsets.all(12),
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(color: PdfColors.grey300),
                  borderRadius: pw.BorderRadius.circular(6),
                ),
                child: pw.Column(
                  children: [
                    pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [
                        pw.Text('Payment Status:', style: const pw.TextStyle(fontSize: 10)),
                        pw.Text(
                          invoice.paymentStatus,
                          style: pw.TextStyle(
                            fontSize: 10,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    pw.SizedBox(height: 4),
                    pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [
                        pw.Text('Method:', style: const pw.TextStyle(fontSize: 10)),
                        pw.Text(invoice.paymentMethod, style: const pw.TextStyle(fontSize: 10)),
                      ],
                    ),
                    pw.Divider(),
                    pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [
                        pw.Text(
                          'TOTAL',
                          style: pw.TextStyle(
                            fontSize: 13,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                        pw.Text(
                          'Rs. ${invoice.totalAmount.toStringAsFixed(2)}',
                          style: pw.TextStyle(
                            fontSize: 13,
                            fontWeight: pw.FontWeight.bold,
                            color: PdfColor.fromHex('#0F4C81'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            pw.Spacer(),
            pw.Divider(color: PdfColors.grey300),
            pw.Text(
              'Generated by QuickBill Fleet & Vehicle Billing Management',
              style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600),
            ),
          ],
        ),
      ),
    );

    return doc.save();
  }

  pw.Widget _infoBox(String title, List<String> lines) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColors.grey300),
        borderRadius: pw.BorderRadius.circular(6),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            title,
            style: pw.TextStyle(
              fontWeight: pw.FontWeight.bold,
              fontSize: 10,
              color: PdfColor.fromHex('#0F4C81'),
            ),
          ),
          pw.SizedBox(height: 6),
          ...lines.map(
            (l) => pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 2),
              child: pw.Text(l, style: const pw.TextStyle(fontSize: 10)),
            ),
          ),
        ],
      ),
    );
  }

  /// Saves PDF bytes to the app's local documents directory (never in SQLite).
  Future<({String path, int sizeBytes})> saveInvoicePdf(
    Invoice invoice, {
    UserProfile? owner,
  }) async {
    final bytes = await buildInvoicePdfBytes(invoice, owner: owner);
    final dir = await getPdfDirectory(invoice.userId);
    final safeName = invoice.invoiceNumber.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final filePath = p.join(dir.path, '${safeName}_${invoice.id}.pdf');
    final file = File(filePath);
    await file.writeAsBytes(bytes, flush: true);
    return (path: file.path, sizeBytes: bytes.length);
  }

  Future<int> calculateLocalStorageUsed(String userId) async {
    int total = 0;
    final pdfDir = await getPdfDirectory(userId);
    if (await pdfDir.exists()) {
      await for (final entity in pdfDir.list(recursive: true)) {
        if (entity is File) {
          total += await entity.length();
        }
      }
    }
    final archiveDir = await getArchiveDirectory(userId);
    if (await archiveDir.exists()) {
      await for (final entity in archiveDir.list(recursive: true)) {
        if (entity is File) {
          total += await entity.length();
        }
      }
    }
    return total;
  }
}
