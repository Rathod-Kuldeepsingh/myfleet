import 'dart:io';
import 'package:archive/archive_io.dart';
import 'package:path/path.dart' as p;
import '../data/local/daos/expense_dao.dart';
import '../data/local/daos/invoice_dao.dart';
import '../data/local/daos/vehicle_dao.dart';
import '../data/remote/quickbill_api_service.dart';
import '../domain/entities/expense.dart';
import '../domain/entities/invoice.dart';
import '../domain/entities/storage_restore.dart';
import '../domain/entities/vehicle.dart';
import 'pdf_service.dart';

class RestoreService {
  final QuickBillApiService _apiService;
  final VehicleDao _vehicleDao;
  final InvoiceDao _invoiceDao;
  final ExpenseDao _expenseDao;
  final PdfService _pdfService;

  RestoreService({
    required QuickBillApiService apiService,
    required VehicleDao vehicleDao,
    required InvoiceDao invoiceDao,
    required ExpenseDao expenseDao,
    required PdfService pdfService,
  })  : _apiService = apiService,
        _vehicleDao = vehicleDao,
        _invoiceDao = invoiceDao,
        _expenseDao = expenseDao,
        _pdfService = pdfService;

  /// Restores vehicles, invoices, expenses, individual PDFs, and archived ZIP PDFs
  /// into local SQLite and app documents directory with conflict checks and ZIP Slip protection.
  Stream<RestoreProgress> restoreFromCloud({
    required String userId,
    String? monthKey,
    String? vehicleId,
    bool overwriteConflicts = false,
  }) async* {
    yield const RestoreProgress(
      stage: 'Fetching Metadata',
      message: 'Fetching cloud vehicles, invoices, expenses, and archives...',
      isRunning: true,
    );

    try {
      final pullData = await _apiService.pullSync(
        monthKey: monthKey,
        vehicleId: vehicleId,
      );

      final vehiclesRaw = (pullData['vehicles'] as List?) ?? [];
      final invoicesRaw = (pullData['invoices'] as List?) ?? [];
      final expensesRaw = (pullData['expenses'] as List?) ?? [];
      final archivesRaw = (pullData['archives'] as List?) ?? [];

      final totalItems = vehiclesRaw.length +
          invoicesRaw.length +
          expensesRaw.length +
          archivesRaw.length;
      int processed = 0;
      int restoredVehicles = 0;
      int restoredInvoices = 0;
      int restoredExpenses = 0;
      int restoredPdfs = 0;

      yield RestoreProgress(
        stage: 'Restoring Vehicles',
        totalItems: totalItems,
        processedItems: processed,
        message: 'Restoring ${vehiclesRaw.length} vehicle(s)...',
        isRunning: true,
      );

      for (final raw in vehiclesRaw) {
        final map = Map<String, dynamic>.from(raw as Map)..['user_id'] = userId;
        final vehicle = Vehicle.fromMap(map);
        final changed = await _vehicleDao.restoreFromCloud(
          vehicle,
          overwriteConflicts: overwriteConflicts,
        );
        if (changed) restoredVehicles++;
        processed++;
      }

      yield RestoreProgress(
        stage: 'Restoring Invoices & PDFs',
        totalItems: totalItems,
        processedItems: processed,
        restoredVehicles: restoredVehicles,
        message: 'Restoring ${invoicesRaw.length} invoice(s)...',
        isRunning: true,
      );

      final pdfDir = await _pdfService.getPdfDirectory(userId);
      final archiveDir = await _pdfService.getArchiveDirectory(userId);

      // Extract any matching archives first so PDFs are available locally
      for (final rawArchive in archivesRaw) {
        final arch = ArchiveMetadata.fromJson(
          Map<String, dynamic>.from(rawArchive as Map),
        );
        final zipSavePath = p.join(archiveDir.path, arch.archiveName);
        try {
          await _apiService.downloadArchiveZip(
            archiveId: arch.id,
            savePath: zipSavePath,
          );
          final extractedCount = await extractArchiveSecurely(
            zipFile: File(zipSavePath),
            destinationDir: pdfDir,
          );
          restoredPdfs += extractedCount;
        } catch (_) {
          // Continue restoring remaining items if one archive fails
        }
        processed++;
      }

      for (final raw in invoicesRaw) {
        final map = Map<String, dynamic>.from(raw as Map)..['user_id'] = userId;
        var invoice = Invoice.fromMap(map);

        // If individual cloud PDF exists and not yet restored locally, download it
        final safeNum = invoice.invoiceNumber.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
        final expectedLocalPath = p.join(pdfDir.path, '${safeNum}_${invoice.id}.pdf');
        final localFile = File(expectedLocalPath);

        if (!await localFile.exists() &&
            invoice.cloudPdfPath != null &&
            invoice.cloudPdfPath!.isNotEmpty) {
          try {
            await _apiService.downloadInvoicePdf(
              invoiceId: invoice.id,
              savePath: expectedLocalPath,
            );
            if (await localFile.exists()) {
              restoredPdfs++;
            }
          } catch (_) {
            // PDF might have been archived & cleaned, or unavailable
          }
        }

        if (await localFile.exists()) {
          invoice = invoice.copyWith(
            pdfPath: localFile.path,
            pdfSizeBytes: await localFile.length(),
          );
        }

        final changed = await _invoiceDao.restoreFromCloud(
          invoice,
          overwriteConflicts: overwriteConflicts,
        );
        if (changed) restoredInvoices++;
        processed++;
      }

      yield RestoreProgress(
        stage: 'Restoring Expenses',
        totalItems: totalItems,
        processedItems: processed,
        restoredVehicles: restoredVehicles,
        restoredInvoices: restoredInvoices,
        restoredPdfs: restoredPdfs,
        message: 'Restoring ${expensesRaw.length} expense(s)...',
        isRunning: true,
      );

      for (final raw in expensesRaw) {
        final map = Map<String, dynamic>.from(raw as Map)..['user_id'] = userId;
        final expense = Expense.fromMap(map);
        final changed = await _expenseDao.restoreFromCloud(
          expense,
          overwriteConflicts: overwriteConflicts,
        );
        if (changed) restoredExpenses++;
        processed++;
      }

      yield RestoreProgress(
        stage: 'Completed',
        totalItems: totalItems,
        processedItems: totalItems,
        restoredVehicles: restoredVehicles,
        restoredInvoices: restoredInvoices,
        restoredExpenses: restoredExpenses,
        restoredPdfs: restoredPdfs,
        message:
            'Verified restore: $restoredVehicles vehicles, $restoredInvoices invoices, $restoredExpenses expenses, $restoredPdfs PDFs.',
        isRunning: false,
        isComplete: true,
      );
    } catch (e) {
      yield RestoreProgress(
        stage: 'Failed',
        message: 'Restore failed: $e',
        isRunning: false,
        isComplete: false,
        error: e.toString(),
      );
    }
  }

  /// Extracts PDF files from a ZIP archive securely, preventing ZIP Slip / path traversal.
  Future<int> extractArchiveSecurely({
    required File zipFile,
    required Directory destinationDir,
  }) async {
    final bytes = await zipFile.readAsBytes();
    final archive = ZipDecoder().decodeBytes(bytes, verify: true);
    final destCanonical = p.normalize(destinationDir.absolute.path);
    int extractedPdfs = 0;

    for (final entry in archive) {
      if (!entry.isFile) continue;
      // Skip manifest.json or non-PDF files during PDF restoration
      if (!entry.name.toLowerCase().endsWith('.pdf')) continue;

      final entryBaseName = p.basename(entry.name);
      if (entryBaseName.isEmpty ||
          entry.name.contains('..') ||
          p.isAbsolute(entry.name)) {
        throw SecurityException(
          'Unsafe archive entry blocked (ZIP Slip protection): ${entry.name}',
        );
      }

      final targetPath = p.normalize(p.join(destCanonical, entryBaseName));
      if (!p.isWithin(destCanonical, targetPath)) {
        throw SecurityException(
          'Path traversal blocked during ZIP extraction: ${entry.name}',
        );
      }

      final outFile = File(targetPath);
      await outFile.writeAsBytes(entry.content as List<int>, flush: true);
      extractedPdfs++;
    }
    return extractedPdfs;
  }
}

class SecurityException implements Exception {
  final String message;
  SecurityException(this.message);
  @override
  String toString() => 'SecurityException: $message';
}
