import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/services.dart' show rootBundle;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../../core/constants/app_constants.dart';
import '../../core/utils/formatters.dart';
import '../../domain/entities/invoice.dart';
import '../../domain/entities/user_profile.dart';

/// Controls what is displayed above the Authorized Signatory divider on PDFs.
enum SignatureDisplayMode {
  /// Prints the signatory / company name cleanly (default bill format).
  name,

  /// Renders the user's drawn digital signature PNG.
  drawn,

  /// Leaves a clean blank space above the signatory line for manual signing/stamping.
  none,
}

/// Persisted per-user Authorized Signatory configuration for invoice PDFs.
class SignatureConfig {
  final SignatureDisplayMode mode;
  final String? signatoryName;
  final Uint8List? signatureBytes;

  const SignatureConfig({
    this.mode = SignatureDisplayMode.name,
    this.signatoryName,
    this.signatureBytes,
  });
}

class PdfService {
  final Future<Directory> Function() _documentsDirectoryProvider;

  PdfService({Future<Directory> Function()? documentsDirectoryProvider})
      : _documentsDirectoryProvider =
            documentsDirectoryProvider ?? getApplicationDocumentsDirectory;

  static final _navy = PdfColor.fromHex('#1A3256');
  static final _gold = PdfColor.fromHex('#D97706');
  static final _goldLight = PdfColor.fromHex('#FFFBEB');
  static final _goldBorder = PdfColor.fromHex('#EAB308');
  static final _goldAmount = PdfColor.fromHex('#FBBF24');
  static final _borderGrey = PdfColor.fromHex('#CBD5E1');
  static final _mutedGrey = PdfColor.fromHex('#64748B');
  static final _softBg = PdfColor.fromHex('#F8FAFC');

  static pw.Font? _cachedRegular;
  static pw.Font? _cachedBold;

  Future<({pw.ThemeData? theme, bool supportsRupee})> _loadPdfTheme() async {
    try {
      if (_cachedRegular == null || _cachedBold == null) {
        final regBytes = await _loadFontBytes('assets/fonts/Roboto-Regular.ttf');
        final boldBytes = await _loadFontBytes('assets/fonts/Roboto-Bold.ttf');
        if (regBytes != null && boldBytes != null) {
          _cachedRegular = pw.Font.ttf(regBytes);
          _cachedBold = pw.Font.ttf(boldBytes);
        }
      }
      if (_cachedRegular != null && _cachedBold != null) {
        return (
          theme: pw.ThemeData.withFont(
            base: _cachedRegular!,
            bold: _cachedBold!,
          ),
          supportsRupee: true,
        );
      }
    } catch (_) {
      // Fallback to built-in Helvetica if assets cannot be resolved.
    }
    return (theme: null, supportsRupee: false);
  }

  Future<ByteData?> _loadFontBytes(String assetPath) async {
    try {
      return await rootBundle.load(assetPath);
    } catch (_) {
      final localFile = File(assetPath);
      if (await localFile.exists()) {
        final bytes = await localFile.readAsBytes();
        return ByteData.sublistView(bytes);
      }
    }
    return null;
  }

  Future<Directory> getPdfDirectory(String userId) async {
    final docs = await _documentsDirectoryProvider();
    final dir = Directory(p.join(docs.path, AppConstants.pdfFolderName, userId));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<Directory> getArchiveDirectory(String userId) async {
    final docs = await _documentsDirectoryProvider();
    final dir = Directory(p.join(docs.path, AppConstants.archiveFolderName, userId));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<File> _signatureFile(String userId) async {
    final dir = await getPdfDirectory(userId);
    return File(p.join(dir.path, 'authorized_signature.png'));
  }

  Future<File> _signatureModeFile(String userId) async {
    final dir = await getPdfDirectory(userId);
    return File(p.join(dir.path, 'signature_mode.txt'));
  }

  Future<File> _signatoryNameFile(String userId) async {
    final dir = await getPdfDirectory(userId);
    return File(p.join(dir.path, 'signatory_name.txt'));
  }

  Future<void> saveSignatureBytes(String userId, Uint8List pngBytes) async {
    final file = await _signatureFile(userId);
    await file.writeAsBytes(pngBytes, flush: true);
  }

  Future<Uint8List?> loadSignatureBytes(String userId) async {
    try {
      final file = await _signatureFile(userId);
      if (await file.exists()) {
        return file.readAsBytes();
      }
    } catch (_) {
      // Safe fallback in unit tests or headless environments without path_provider.
    }
    return null;
  }

  Future<void> clearSignature(String userId) async {
    final file = await _signatureFile(userId);
    if (await file.exists()) {
      await file.delete();
    }
  }

  Future<void> saveSignatureConfig(
    String userId, {
    required SignatureDisplayMode mode,
    String? signatoryName,
  }) async {
    final modeFile = await _signatureModeFile(userId);
    await modeFile.writeAsString(mode.name, flush: true);

    final nameFile = await _signatoryNameFile(userId);
    final trimmed = signatoryName?.trim() ?? '';
    if (trimmed.isEmpty) {
      if (await nameFile.exists()) await nameFile.delete();
    } else {
      await nameFile.writeAsString(trimmed, flush: true);
    }
  }

  Future<SignatureConfig> loadSignatureConfig(String userId) async {
    try {
      final bytes = await loadSignatureBytes(userId);
      final modeFile = await _signatureModeFile(userId);
      final nameFile = await _signatoryNameFile(userId);

      var mode = SignatureDisplayMode.name;
      if (await modeFile.exists()) {
        final rawMode = (await modeFile.readAsString()).trim();
        for (final m in SignatureDisplayMode.values) {
          if (m.name == rawMode) {
            mode = m;
            break;
          }
        }
      }
      // If user chose drawn mode without a saved image, fall back to name format cleanly.
      if (mode == SignatureDisplayMode.drawn && (bytes == null || bytes.isEmpty)) {
        mode = SignatureDisplayMode.name;
      }

      String? customName;
      if (await nameFile.exists()) {
        final rawName = (await nameFile.readAsString()).trim();
        if (rawName.isNotEmpty) customName = rawName;
      }

      return SignatureConfig(
        mode: mode,
        signatoryName: customName,
        signatureBytes: bytes,
      );
    } catch (_) {
      return const SignatureConfig();
    }
  }

  Future<Uint8List> buildInvoicePdfBytes(
    Invoice invoice, {
    UserProfile? owner,
    Uint8List? signatureBytes,
    SignatureDisplayMode? signatureMode,
    String? signatoryName,
  }) async {
    final fontSetup = await _loadPdfTheme();
    final currency = fontSetup.supportsRupee ? '₹' : 'Rs.';
    final emDash = fontSetup.supportsRupee ? '—' : '-';

    final doc = pw.Document(theme: fontSetup.theme);

    final brandName = (owner?.companyName?.trim().isNotEmpty == true)
        ? owner!.companyName!.trim().toUpperCase()
        : (owner?.fullName.trim().isNotEmpty == true)
            ? owner!.fullName.trim().toUpperCase()
            : 'QUICKBILL FLEET';
    final initials = brandName
        .split(RegExp(r'\s+'))
        .where((s) => s.isNotEmpty)
        .take(3)
        .map((s) => s[0])
        .join();
    final companyAddress = owner?.companyAddress?.trim().isNotEmpty == true
        ? owner!.companyAddress!.trim()
        : 'Fleet Operations Office';
    final contactPhone = owner?.phone?.trim().isNotEmpty == true
        ? owner!.phone!.trim()
        : '-';
    final contactEmail = owner?.email.trim().isNotEmpty == true
        ? owner!.email.trim()
        : '-';

    final durationText = Formatters.durationHrMin(
      invoice.startDateTime,
      invoice.endDateTime,
    );
    final totalDays = Formatters.totalTripDays(
      invoice.startDateTime,
      invoice.endDateTime,
    );
    final descriptionText = invoice.tripDescription.trim().isNotEmpty
        ? invoice.tripDescription.trim().toUpperCase()
        : (invoice.customerAddress.trim().isNotEmpty
            ? invoice.customerAddress.trim().toUpperCase()
            : '${invoice.vehicleType.toUpperCase()} TRIP');

    final resolvedMode = signatureMode ??
        ((signatureBytes != null && signatureBytes.isNotEmpty)
            ? SignatureDisplayMode.drawn
            : SignatureDisplayMode.name);
    final resolvedSignatory = (signatoryName?.trim().isNotEmpty == true)
        ? signatoryName!.trim().toUpperCase()
        : brandName;

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(28, 28, 28, 22),
        build: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            _buildHeader(
              brandName: brandName,
              initials: initials.isNotEmpty ? initials : 'QB',
              emDash: emDash,
              invoice: invoice,
            ),
            pw.SizedBox(height: 16),

            // Equal-height Company Address & Trip Details cards
            pw.Table(
              columnWidths: const {
                0: pw.FlexColumnWidth(1),
                1: pw.FixedColumnWidth(12),
                2: pw.FlexColumnWidth(1),
              },
              children: [
                pw.TableRow(
                  verticalAlignment: pw.TableCellVerticalAlignment.full,
                  children: [
                    _borderedCard(
                      title: 'COMPANY ADDRESS & INFO',
                      children: [
                        pw.Text(
                          companyAddress,
                          style: pw.TextStyle(
                            fontSize: 8.8,
                            fontWeight: pw.FontWeight.bold,
                            height: 1.35,
                          ),
                        ),
                        pw.SizedBox(height: 5),
                        _kvLine('Contact', contactPhone),
                        _kvLine('E-mail', contactEmail),
                      ],
                    ),
                    pw.SizedBox(width: 12),
                    _borderedCard(
                      title: 'TRIP & VEHICLE DETAILS',
                      children: [
                        _kvLine('Duty Type', invoice.dutyType.toUpperCase()),
                        _kvLine('Vehicle No', invoice.vehicleNumber),
                        _kvLine('Vehicle Type', invoice.vehicleType.toUpperCase()),
                        _kvLine(
                          'Start',
                          '${Formatters.slashDate(invoice.startDateTime)} @ ${Formatters.time12(invoice.startDateTime)}',
                        ),
                        _kvLine(
                          'Close',
                          '${Formatters.slashDate(invoice.endDateTime)} @ ${Formatters.time12(invoice.endDateTime)}',
                        ),
                        pw.Row(
                          children: [
                            _inlineBoldPair('Total Hours', durationText),
                            pw.SizedBox(width: 14),
                            _inlineBoldPair('Total Days', '$totalDays'),
                          ],
                        ),
                        if (invoice.startingKm > 0 || invoice.closingKm > 0) ...[
                          pw.SizedBox(height: 2),
                          _kvLine(
                            'Odometer',
                            '${invoice.startingKm.toStringAsFixed(0)} - ${invoice.closingKm.toStringAsFixed(0)} KM',
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ],
            ),
            pw.SizedBox(height: 12),

            _buildBilledToBox(invoice),
            pw.SizedBox(height: 14),

            // INVOICE DETAILS Banner + Structured Table
            pw.Container(
              padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: pw.BoxDecoration(
                color: _navy,
                borderRadius: pw.BorderRadius.circular(4),
              ),
              child: pw.Text(
                'INVOICE DETAILS',
                style: pw.TextStyle(
                  color: PdfColors.white,
                  fontSize: 9.5,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ),
            pw.SizedBox(height: 8),

            _buildDetailsTable(
              invoice: invoice,
              descriptionText: descriptionText,
              currency: currency,
            ),
            pw.SizedBox(height: 10),

            // TOTAL DUE AMOUNT Banner
            pw.Container(
              padding: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: pw.BoxDecoration(
                color: _navy,
                borderRadius: pw.BorderRadius.circular(5),
              ),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text(
                    'TOTAL DUE AMOUNT:',
                    style: pw.TextStyle(
                      color: PdfColors.white,
                      fontSize: 11,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.Text(
                    '$currency ${invoice.totalAmount.toStringAsFixed(2)}',
                    style: pw.TextStyle(
                      color: _goldAmount,
                      fontSize: 12.5,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
            pw.SizedBox(height: 9),

            // Amount in Words
            pw.RichText(
              text: pw.TextSpan(
                style: const pw.TextStyle(fontSize: 8.8, color: PdfColors.black),
                children: [
                  pw.TextSpan(
                    text: 'Amount in Words: ',
                    style: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: _navy),
                  ),
                  pw.TextSpan(
                    text: Formatters.amountInWords(invoice.totalAmount),
                    style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                  ),
                ],
              ),
            ),
            pw.SizedBox(height: 16),

            // Terms & Conditions + Authorized Signatory
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                pw.Expanded(
                  flex: 3,
                  child: _buildTermsColumn(),
                ),
                pw.SizedBox(width: 28),
                pw.Expanded(
                  flex: 2,
                  child: _buildSignatureBlock(
                    mode: resolvedMode,
                    signatoryName: resolvedSignatory,
                    brandName: brandName,
                    signatureBytes: signatureBytes,
                  ),
                ),
              ],
            ),

            pw.Spacer(),
            pw.Divider(color: _borderGrey, thickness: 0.6),
            pw.SizedBox(height: 2),
            pw.Text(
              '$brandName | Contact: $contactPhone | E-mail: $contactEmail',
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(fontSize: 8, color: _mutedGrey),
            ),
          ],
        ),
      ),
    );

    return doc.save();
  }

  pw.Widget _buildHeader({
    required String brandName,
    required String initials,
    required String emDash,
    required Invoice invoice,
  }) {
    return pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      crossAxisAlignment: pw.CrossAxisAlignment.center,
      children: [
        pw.Expanded(
          child: pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              // Double-ring monogram emblem matching reference bill
              pw.Container(
                width: 54,
                height: 54,
                padding: const pw.EdgeInsets.all(4),
                decoration: pw.BoxDecoration(
                  color: PdfColors.white,
                  border: pw.Border.all(color: _borderGrey, width: 0.9),
                  borderRadius: pw.BorderRadius.circular(8),
                ),
                child: pw.Container(
                  alignment: pw.Alignment.center,
                  decoration: pw.BoxDecoration(
                    shape: pw.BoxShape.circle,
                    border: pw.Border.all(color: _navy, width: 1.4),
                  ),
                  child: pw.Container(
                    width: 34,
                    height: 34,
                    alignment: pw.Alignment.center,
                    decoration: pw.BoxDecoration(
                      shape: pw.BoxShape.circle,
                      border: pw.Border.all(color: _navy, width: 0.6),
                    ),
                    child: pw.Text(
                      initials,
                      style: pw.TextStyle(
                        color: _navy,
                        fontSize: initials.length > 2 ? 10 : 12,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ),
              pw.SizedBox(width: 12),
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      brandName,
                      style: pw.TextStyle(
                        color: _navy,
                        fontSize: 17,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.SizedBox(height: 2),
                    pw.Text(
                      'TOUR & TRAVELS',
                      style: pw.TextStyle(
                        color: _gold,
                        fontSize: 10,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.SizedBox(height: 2),
                    pw.Text(
                      '$emDash SAFE JOURNEY, HAPPY JOURNEY $emDash',
                      style: pw.TextStyle(
                        color: _mutedGrey,
                        fontSize: 8,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        pw.SizedBox(width: 12),
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.end,
          children: [
            pw.Text(
              'INVOICE',
              style: pw.TextStyle(
                color: _navy,
                fontSize: 20,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
            pw.SizedBox(height: 4),
            pw.Container(
              padding: const pw.EdgeInsets.symmetric(horizontal: 16, vertical: 4.5),
              decoration: pw.BoxDecoration(
                color: _navy,
                borderRadius: pw.BorderRadius.circular(5),
              ),
              child: pw.Text(
                'NO: ${invoice.invoiceNumber}',
                style: pw.TextStyle(
                  color: PdfColors.white,
                  fontSize: 10,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ),
            pw.SizedBox(height: 5),
            pw.Text(
              'Date: ${Formatters.slashDate(invoice.invoiceDate)}',
              style: pw.TextStyle(
                color: _navy,
                fontSize: 9.5,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
          ],
        ),
      ],
    );
  }

  pw.Widget _buildBilledToBox(Invoice invoice) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(12),
      decoration: pw.BoxDecoration(
        color: PdfColors.white,
        border: pw.Border.all(color: _borderGrey, width: 0.9),
        borderRadius: pw.BorderRadius.circular(8),
      ),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          pw.Expanded(
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'BILLED TO:',
                  style: pw.TextStyle(
                    color: _mutedGrey,
                    fontSize: 8.2,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.SizedBox(height: 4),
                pw.RichText(
                  text: pw.TextSpan(
                    style: const pw.TextStyle(fontSize: 9.2, color: PdfColors.black),
                    children: [
                      const pw.TextSpan(text: 'Company Name: '),
                      pw.TextSpan(
                        text: invoice.customerName.toUpperCase(),
                        style: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: _navy),
                      ),
                    ],
                  ),
                ),
                if (invoice.customerAddress.trim().isNotEmpty) ...[
                  pw.SizedBox(height: 3),
                  pw.RichText(
                    text: pw.TextSpan(
                      style: const pw.TextStyle(fontSize: 8.6, color: PdfColors.black),
                      children: [
                        const pw.TextSpan(text: 'Address: '),
                        pw.TextSpan(
                          text: invoice.customerAddress.trim().toUpperCase(),
                          style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
                ],
                if (invoice.bookedBy?.trim().isNotEmpty == true) ...[
                  pw.SizedBox(height: 3),
                  pw.Text(
                    'Booked By: ${invoice.bookedBy!.trim()}',
                    style: const pw.TextStyle(fontSize: 8.5),
                  ),
                ],
              ],
            ),
          ),
          if (invoice.guestName?.trim().isNotEmpty == true) ...[
            pw.SizedBox(width: 14),
            pw.Container(
              padding: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: pw.BoxDecoration(
                color: _goldLight,
                border: pw.Border.all(color: _goldBorder, width: 0.9),
                borderRadius: pw.BorderRadius.circular(6),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    'GUEST NAME',
                    style: pw.TextStyle(
                      color: _gold,
                      fontSize: 7.5,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.SizedBox(height: 2),
                  pw.Text(
                    invoice.guestName!.trim().toUpperCase(),
                    style: pw.TextStyle(
                      color: _navy,
                      fontSize: 9.5,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  pw.Widget _buildDetailsTable({
    required Invoice invoice,
    required String descriptionText,
    required String currency,
  }) {
    final isLocal = invoice.dutyType == 'Local';
    final kmCharge = (invoice.totalKm + invoice.extraKm) * invoice.perKmRate;
    final extraKmCharge = invoice.extraKm * invoice.perKmRate;
    final extraHrCharge = invoice.extraHours * invoice.extraHourRate;

    String moneyOrDash(double v) => v > 0 ? '$currency ${v.toStringAsFixed(2)}' : '-';
    String compactOrDash(double v) {
      if (v <= 0) return '-';
      return v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);
    }

    final List<String> headers;
    final Map<int, pw.TableColumnWidth> columnWidths;
    final List<List<String>> bodyRows;

    if (isLocal) {
      headers = [
        'DESCRIPTION',
        'LOCAL\nCHG',
        'TOTAL\nKMs',
        'DA',
        'TOLL &\nTAX',
        'EX. KM',
        'EX. HR',
        'EX. KM $currency',
        'EX. HR $currency',
        'TOTAL ($currency)',
      ];
      columnWidths = const {
        0: pw.FlexColumnWidth(2.0),
        1: pw.FlexColumnWidth(0.85),
        2: pw.FlexColumnWidth(0.85),
        3: pw.FlexColumnWidth(0.6),
        4: pw.FlexColumnWidth(0.8),
        5: pw.FlexColumnWidth(0.7),
        6: pw.FlexColumnWidth(0.7),
        7: pw.FlexColumnWidth(1.0),
        8: pw.FlexColumnWidth(1.0),
        9: pw.FlexColumnWidth(1.15),
      };

      final baseSubtotal = invoice.localBaseFare + invoice.dailyAllowance + invoice.tollAndTax;
      final extraSubtotal = extraKmCharge + extraHrCharge;
      final hasExtras = extraKmCharge > 0 ||
          extraHrCharge > 0 ||
          invoice.extraKm > 0 ||
          invoice.extraHours > 0;

      bodyRows = [
        [
          descriptionText,
          compactOrDash(invoice.localBaseFare),
          compactOrDash(invoice.totalKm),
          compactOrDash(invoice.dailyAllowance),
          compactOrDash(invoice.tollAndTax),
          compactOrDash(invoice.extraKm),
          compactOrDash(invoice.extraHours),
          compactOrDash(invoice.perKmRate),
          compactOrDash(invoice.extraHourRate),
          '$currency ${baseSubtotal.toStringAsFixed(2)}',
        ],
        if (hasExtras)
          [
            'Extra Charges',
            '',
            '',
            '',
            '',
            '',
            '',
            extraKmCharge > 0 ? '$currency ${extraKmCharge.toStringAsFixed(2)}' : '-',
            extraHrCharge > 0 ? '$currency ${extraHrCharge.toStringAsFixed(2)}' : '-',
            '$currency ${extraSubtotal.toStringAsFixed(2)}',
          ],
      ];
    } else {
      headers = [
        'DESCRIPTION',
        'TOTAL\nKMs',
        'RATE /\nKM ($currency)',
        'KM CHG\n($currency)',
        'DA',
        'TOLL &\nTAX',
        'TOTAL ($currency)',
      ];
      columnWidths = const {
        0: pw.FlexColumnWidth(2.4),
        1: pw.FlexColumnWidth(0.95),
        2: pw.FlexColumnWidth(0.95),
        3: pw.FlexColumnWidth(1.15),
        4: pw.FlexColumnWidth(0.75),
        5: pw.FlexColumnWidth(0.95),
        6: pw.FlexColumnWidth(1.3),
      };

      bodyRows = [
        [
          descriptionText,
          compactOrDash(invoice.totalKm + invoice.extraKm),
          compactOrDash(invoice.perKmRate),
          moneyOrDash(kmCharge),
          compactOrDash(invoice.dailyAllowance),
          compactOrDash(invoice.tollAndTax),
          '$currency ${(kmCharge + invoice.dailyAllowance + invoice.tollAndTax).toStringAsFixed(2)}',
        ],
      ];
    }

    List<String> trailingSummaryRow(String label, String amountText) => [
          label,
          for (var i = 1; i < headers.length - 1; i++) '',
          amountText,
        ];

    if (invoice.additionalCharges > 0) {
      bodyRows.add(
        trailingSummaryRow(
          'ADDITIONAL CHARGES',
          moneyOrDash(invoice.additionalCharges),
        ),
      );
    }
    if (invoice.officeWithdrawal > 0) {
      bodyRows.add(
        trailingSummaryRow(
          'OFFICE / PARTY WITHDRAWAL (LESS)',
          '- $currency ${invoice.officeWithdrawal.toStringAsFixed(2)}',
        ),
      );
    }

    final headerFontSize = isLocal ? 6.8 : 7.6;
    final bodyFontSize = isLocal ? 7.5 : 8.4;
    final hPad = isLocal ? 3.5 : 6.0;

    pw.Widget cellText(
      String text, {
      required pw.Alignment alignment,
      bool isHeader = false,
      bool isBold = false,
    }) {
      return pw.Container(
        alignment: alignment,
        padding: pw.EdgeInsets.symmetric(
          horizontal: hPad,
          vertical: isHeader ? 7 : 8,
        ),
        child: pw.Text(
          text,
          textAlign: alignment == pw.Alignment.center
              ? pw.TextAlign.center
              : (alignment == pw.Alignment.centerRight
                  ? pw.TextAlign.right
                  : pw.TextAlign.left),
          style: pw.TextStyle(
            color: isHeader ? PdfColors.white : PdfColors.black,
            fontSize: isHeader ? headerFontSize : bodyFontSize,
            fontWeight: (isHeader || isBold) ? pw.FontWeight.bold : pw.FontWeight.normal,
          ),
        ),
      );
    }

    pw.Alignment colAlign(int colIndex) {
      if (colIndex == 0) return pw.Alignment.centerLeft;
      if (colIndex == headers.length - 1) return pw.Alignment.centerRight;
      return pw.Alignment.center;
    }

    final totalRow = trailingSummaryRow(
      'TOTAL AMOUNT',
      '$currency ${invoice.totalAmount.toStringAsFixed(2)}',
    );

    return pw.Table(
      border: pw.TableBorder.all(color: _borderGrey, width: 0.7),
      columnWidths: columnWidths,
      children: [
        pw.TableRow(
          decoration: pw.BoxDecoration(color: _navy),
          children: [
            for (var i = 0; i < headers.length; i++)
              cellText(headers[i], alignment: colAlign(i), isHeader: true),
          ],
        ),
        for (final row in bodyRows)
          pw.TableRow(
            decoration: const pw.BoxDecoration(color: PdfColors.white),
            children: [
              for (var i = 0; i < row.length; i++)
                cellText(row[i], alignment: colAlign(i)),
            ],
          ),
        pw.TableRow(
          decoration: const pw.BoxDecoration(color: PdfColors.white),
          children: [
            for (var i = 0; i < totalRow.length; i++)
              cellText(
                totalRow[i],
                alignment: colAlign(i),
                isBold: i == 0 || i == totalRow.length - 1,
              ),
          ],
        ),
      ],
    );
  }

  pw.Widget _buildTermsColumn() {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          'Terms & Conditions:',
          style: pw.TextStyle(
            color: _navy,
            fontSize: 9,
            fontWeight: pw.FontWeight.bold,
          ),
        ),
        pw.SizedBox(height: 5),
        pw.Text(
          '1. Payment is strictly due within 30 days from invoice date.\n'
          '2. Toll tax, parking, and state permit charges extra as per actuals.\n'
          '3. Kilometers and hours will be calculated from garage to garage.\n'
          '4. All disputes are subject to local jurisdiction only.\n'
          '5. Safe journey, happy journey!',
          style: pw.TextStyle(
            fontSize: 7.8,
            color: _mutedGrey,
            height: 1.4,
          ),
        ),
      ],
    );
  }

  pw.Widget _buildSignatureBlock({
    required SignatureDisplayMode mode,
    required String signatoryName,
    required String brandName,
    Uint8List? signatureBytes,
  }) {
    final hasBytes = signatureBytes != null && signatureBytes.isNotEmpty;

    pw.Widget topContent;
    if (mode == SignatureDisplayMode.drawn && hasBytes) {
      topContent = pw.Container(
        height: 36,
        alignment: pw.Alignment.center,
        child: pw.Image(
          pw.MemoryImage(signatureBytes),
          height: 34,
          fit: pw.BoxFit.contain,
        ),
      );
    } else if (mode == SignatureDisplayMode.none) {
      topContent = pw.SizedBox(height: 26);
    } else {
      topContent = pw.Padding(
        padding: const pw.EdgeInsets.only(bottom: 3),
        child: pw.Text(
          signatoryName,
          textAlign: pw.TextAlign.center,
          style: pw.TextStyle(
            color: _navy,
            fontSize: 9.2,
            fontWeight: pw.FontWeight.bold,
          ),
        ),
      );
    }

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.center,
      children: [
        topContent,
        pw.Container(height: 0.9, color: _navy),
        pw.SizedBox(height: 4),
        pw.Text(
          'Authorized Signatory',
          textAlign: pw.TextAlign.center,
          style: pw.TextStyle(
            fontSize: 8,
            color: _mutedGrey,
          ),
        ),
        pw.SizedBox(height: 2),
        pw.Text(
          'For, $brandName',
          textAlign: pw.TextAlign.center,
          style: pw.TextStyle(
            color: _navy,
            fontSize: 8.5,
            fontWeight: pw.FontWeight.bold,
          ),
        ),
      ],
    );
  }

  pw.Widget _borderedCard({
    required String title,
    required List<pw.Widget> children,
  }) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(11),
      decoration: pw.BoxDecoration(
        color: _softBg,
        border: pw.Border.all(color: _borderGrey, width: 0.9),
        borderRadius: pw.BorderRadius.circular(8),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            title,
            style: pw.TextStyle(
              color: _mutedGrey,
              fontSize: 8.2,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
          pw.SizedBox(height: 6),
          ...children,
        ],
      ),
    );
  }

  pw.Widget _kvLine(String label, String value) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 3),
      child: pw.RichText(
        text: pw.TextSpan(
          style: const pw.TextStyle(fontSize: 8.6, color: PdfColors.black),
          children: [
            pw.TextSpan(text: '$label: '),
            pw.TextSpan(
              text: value,
              style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
            ),
          ],
        ),
      ),
    );
  }

  pw.Widget _inlineBoldPair(String label, String value) {
    return pw.RichText(
      text: pw.TextSpan(
        style: const pw.TextStyle(fontSize: 8.6, color: PdfColors.black),
        children: [
          pw.TextSpan(text: '$label: '),
          pw.TextSpan(
            text: value,
            style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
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
    final sigConfig = await loadSignatureConfig(invoice.userId);
    final bytes = await buildInvoicePdfBytes(
      invoice,
      owner: owner,
      signatureBytes: sigConfig.signatureBytes,
      signatureMode: sigConfig.mode,
      signatoryName: sigConfig.signatoryName,
    );
    final dir = await getPdfDirectory(invoice.userId);
    final safeName = invoice.invoiceNumber.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final filePath = p.join(dir.path, '${safeName}_${invoice.id}.pdf');
    final file = File(filePath);
    await file.writeAsBytes(bytes, flush: true);
    return (path: file.path, sizeBytes: bytes.length);
  }

  /// Resolves an invoice PDF on disk even if iOS changed the app sandbox container UUID.
  Future<File?> resolveInvoicePdfFile(
    String userId,
    String invoiceId, {
    String? storedPath,
    String? invoiceNumber,
  }) async {
    if (storedPath != null && storedPath.isNotEmpty) {
      final direct = File(storedPath);
      if (await direct.exists()) {
        return direct;
      }
    }

    try {
      final dir = await getPdfDirectory(userId);
      if (storedPath != null && storedPath.isNotEmpty) {
        final byBasename = File(p.join(dir.path, p.basename(storedPath)));
        if (await byBasename.exists()) {
          return byBasename;
        }
      }
      if (invoiceNumber != null && invoiceNumber.isNotEmpty) {
        final safeName = invoiceNumber.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
        final byInvoiceNum = File(p.join(dir.path, '${safeName}_$invoiceId.pdf'));
        if (await byInvoiceNum.exists()) {
          return byInvoiceNum;
        }
      }
      if (await dir.exists()) {
        await for (final entity in dir.list()) {
          if (entity is File &&
              (entity.path.endsWith('_$invoiceId.pdf') ||
                  p.basename(entity.path) == '$invoiceId.pdf')) {
            return entity;
          }
        }
      }
    } catch (_) {
      // Safe fallback when path_provider is unavailable in unit tests.
    }
    return null;
  }

  /// Deletes the local PDF file(s) associated with an invoice from device storage.
  Future<void> deleteInvoicePdfFile(
    String userId,
    String invoiceId, {
    String? explicitPath,
  }) async {
    try {
      if (explicitPath != null && explicitPath.isNotEmpty) {
        final f = File(explicitPath);
        if (await f.exists()) {
          await f.delete();
        }
      }
      final dir = await getPdfDirectory(userId);
      if (await dir.exists()) {
        await for (final entity in dir.list()) {
          if (entity is File && entity.path.endsWith('_$invoiceId.pdf')) {
            await entity.delete();
          }
        }
      }
    } catch (_) {
      // Safe fallback if path_provider or local file is unavailable
    }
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
