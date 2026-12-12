import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:uuid/uuid.dart';
import '../core/errors/app_exception.dart';
import '../data/local/daos/expense_dao.dart';
import '../data/local/daos/invoice_dao.dart';
import '../data/local/daos/sync_dao.dart';
import '../data/local/daos/user_dao.dart';
import '../data/local/daos/vehicle_dao.dart';
import '../data/remote/quickbill_api_service.dart';
import '../domain/entities/sync_backup.dart';
import '../domain/entities/vehicle.dart';
import 'pdf_service.dart';

class SyncResult {
  final int processed;
  final int succeeded;
  final int failed;
  final String message;

  const SyncResult({
    required this.processed,
    required this.succeeded,
    required this.failed,
    required this.message,
  });
}

class SyncService {
  final SyncDao _syncDao;
  final VehicleDao _vehicleDao;
  final InvoiceDao _invoiceDao;
  final ExpenseDao _expenseDao;
  final QuickBillApiService _apiService;
  final Future<String?> Function() _tokenProvider;
  final Connectivity _connectivity;
  final PdfService _pdfService;
  final UserDao? _userDao;
  final Uuid _uuid = const Uuid();

  bool _isRunning = false;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;

  SyncService({
    required this._syncDao,
    required VehicleDao vehicleDao,
    required this._invoiceDao,
    required this._expenseDao,
    required this._apiService,
    required this._tokenProvider,
    Connectivity? connectivity,
    PdfService? pdfService,
    UserDao? userDao,
  }) : _vehicleDao = vehicleDao,
       _connectivity = connectivity ?? Connectivity(),
       _pdfService = pdfService ?? PdfService(),
       _userDao = userDao;

  bool get isRunning => _isRunning;

  void startConnectivityWatcher(String Function() activeUserIdProvider) {
    _connectivitySub?.cancel();
    _connectivitySub = _connectivity.onConnectivityChanged.listen((results) {
      final hasNetwork = results.any((r) => r != ConnectivityResult.none);
      if (hasNetwork) {
        final uid = activeUserIdProvider();
        if (uid.isNotEmpty) {
          unawaited(processQueue(uid));
        }
      }
    });
  }

  void dispose() {
    _connectivitySub?.cancel();
  }

  Future<bool> hasInternet() async {
    final results = await _connectivity.checkConnectivity();
    return results.any((r) => r != ConnectivityResult.none);
  }

  /// Processes pending sync queue items asynchronously without blocking UI operations.
  Future<SyncResult> processQueue(String userId) async {
    if (_isRunning) {
      return const SyncResult(
        processed: 0,
        succeeded: 0,
        failed: 0,
        message: 'Sync already in progress.',
      );
    }

    final token = await _tokenProvider();
    if (token == null || token.isEmpty) {
      return const SyncResult(
        processed: 0,
        succeeded: 0,
        failed: 0,
        message: 'Offline mode or unauthenticated; records retained locally.',
      );
    }

    if (!await hasInternet()) {
      return const SyncResult(
        processed: 0,
        succeeded: 0,
        failed: 0,
        message: 'No internet connection; records queued locally.',
      );
    }

    _isRunning = true;
    int succeeded = 0;
    int failed = 0;
    int totalBytes = 0;

    try {
      final items = await _syncDao.getPendingQueue(userId);
      if (items.isEmpty) {
        return const SyncResult(
          processed: 0,
          succeeded: 0,
          failed: 0,
          message: 'All records are up to date.',
        );
      }

      // Separate metadata upserts, deletions, and PDF uploads
      final vehiclesPayload = <Map<String, dynamic>>[];
      final invoicesPayload = <Map<String, dynamic>>[];
      final expensesPayload = <Map<String, dynamic>>[];
      final metadataQueue = <SyncQueueItem>[];
      final deleteQueue = <SyncQueueItem>[];
      final pdfQueue = <SyncQueueItem>[];

      for (final item in items) {
        await _syncDao.markQueueItemStatus(item.id, SyncState.syncing);
        final decoded = jsonDecode(item.payloadJson) as Map<String, dynamic>;
        switch (item.entityType) {
          case 'vehicle':
            if (item.operation == 'delete') {
              deleteQueue.add(item);
            } else {
              vehiclesPayload.add(decoded);
              metadataQueue.add(item);
              await _vehicleDao.updateSyncStatus(
                userId,
                item.entityId,
                SyncState.syncing,
              );
            }
            break;
          case 'invoice':
            if (item.operation == 'delete') {
              deleteQueue.add(item);
            } else {
              invoicesPayload.add(decoded);
              metadataQueue.add(item);
              await _invoiceDao.updateSyncStatus(
                userId,
                item.entityId,
                SyncState.syncing,
              );
            }
            break;
          case 'expense':
            if (item.operation == 'delete') {
              deleteQueue.add(item);
            } else {
              expensesPayload.add(decoded);
              metadataQueue.add(item);
              await _expenseDao.updateSyncStatus(
                userId,
                item.entityId,
                SyncState.syncing,
              );
            }
            break;
          case 'pdf':
            pdfQueue.add(item);
            break;
        }
      }

      // Process cloud deletions for invoices (with PDF cleanup), vehicles, and expenses
      for (final item in deleteQueue) {
        try {
          switch (item.entityType) {
            case 'invoice':
              await _apiService.deleteInvoice(item.entityId);
              break;
            case 'vehicle':
              await _apiService.deleteVehicle(item.entityId);
              break;
            case 'expense':
              await _apiService.deleteExpense(item.entityId);
              break;
          }
          await _syncDao.markQueueItemStatus(item.id, SyncState.synced);
          succeeded++;
        } on NetworkException catch (e) {
          if (e.statusCode == 404) {
            // Never uploaded to cloud (or already deleted)
            await _syncDao.markQueueItemStatus(item.id, SyncState.synced);
            succeeded++;
          } else {
            await _syncDao.markQueueItemStatus(
              item.id,
              SyncState.failed,
              error: e.toString(),
              incrementRetry: true,
            );
            failed++;
          }
        } catch (e) {
          await _syncDao.markQueueItemStatus(
            item.id,
            SyncState.failed,
            error: e.toString(),
            incrementRetry: true,
          );
          failed++;
        }
      }

      // Push metadata batch idempotently
      if (metadataQueue.isNotEmpty) {
        try {
          await _apiService.pushSync(
            vehicles: vehiclesPayload,
            invoices: invoicesPayload,
            expenses: expensesPayload,
          );
          for (final item in metadataQueue) {
            await _syncDao.markQueueItemStatus(item.id, SyncState.synced);
            if (item.entityType == 'vehicle') {
              await _vehicleDao.updateSyncStatus(
                userId,
                item.entityId,
                SyncState.synced,
              );
            } else if (item.entityType == 'invoice') {
              await _invoiceDao.updateSyncStatus(
                userId,
                item.entityId,
                SyncState.synced,
              );
            } else if (item.entityType == 'expense') {
              await _expenseDao.updateSyncStatus(
                userId,
                item.entityId,
                SyncState.synced,
              );
            }
            succeeded++;
          }
        } catch (e) {
          for (final item in metadataQueue) {
            await _syncDao.markQueueItemStatus(
              item.id,
              SyncState.failed,
              error: e.toString(),
              incrementRetry: true,
            );
            if (item.entityType == 'vehicle') {
              await _vehicleDao.updateSyncStatus(
                userId,
                item.entityId,
                SyncState.failed,
              );
            } else if (item.entityType == 'invoice') {
              await _invoiceDao.updateSyncStatus(
                userId,
                item.entityId,
                SyncState.failed,
              );
            } else if (item.entityType == 'expense') {
              await _expenseDao.updateSyncStatus(
                userId,
                item.entityId,
                SyncState.failed,
              );
            }
            failed++;
          }
        }
      }

      // Upload PDFs idempotently
      for (final item in pdfQueue) {
        try {
          final payload = jsonDecode(item.payloadJson) as Map<String, dynamic>;
          final pdfPath = payload['pdf_path'] as String?;
          final invoiceNumber = payload['invoice_number'] as String?;
          if (pdfPath == null || pdfPath.isEmpty) {
            await _syncDao.markQueueItemStatus(item.id, SyncState.synced);
            succeeded++;
            continue;
          }
          File? file = await _pdfService.resolveInvoicePdfFile(
            userId,
            item.entityId,
            storedPath: pdfPath,
            invoiceNumber: invoiceNumber,
          );
          if (file == null) {
            final localInv = await _invoiceDao.getInvoiceById(userId, item.entityId);
            if (localInv != null) {
              final owner = await _userDao?.getUserById(userId);
              final generated = await _pdfService.saveInvoicePdf(
                localInv,
                owner: owner,
              );
              file = File(generated.path);
            }
          }
          if (file == null || !await file.exists()) {
            await _syncDao.markQueueItemStatus(
              item.id,
              SyncState.failed,
              error: 'Local PDF file missing at $pdfPath',
              incrementRetry: true,
            );
            failed++;
            continue;
          }
          final fileLen = await file.length();
          if (file.path != pdfPath) {
            await _invoiceDao.updatePdfMetadata(
              userId: userId,
              invoiceId: item.entityId,
              pdfPath: file.path,
              pdfSizeBytes: fileLen,
            );
          }
          totalBytes += fileLen;
          Map<String, dynamic> uploadResp;
          try {
            uploadResp = await _apiService.uploadInvoicePdf(
              invoiceId: item.entityId,
              pdfFile: file,
            );
          } on NetworkException catch (e) {
            if (e.statusCode != 404) rethrow;
            // Invoice metadata missing on cloud: push local invoice first, then retry PDF upload.
            final localInv = await _invoiceDao.getInvoiceById(userId, item.entityId);
            if (localInv == null) rethrow;
            await _apiService.pushSync(
              vehicles: const [],
              invoices: [localInv.toApiJson()],
              expenses: const [],
            );
            uploadResp = await _apiService.uploadInvoicePdf(
              invoiceId: item.entityId,
              pdfFile: file,
            );
          }
          final cloudPath = uploadResp['cloud_path'] as String?;
          await _invoiceDao.updateSyncStatus(
            userId,
            item.entityId,
            SyncState.synced,
            cloudPdfPath: cloudPath,
          );
          await _syncDao.markQueueItemStatus(item.id, SyncState.synced);
          succeeded++;
        } catch (e) {
          await _syncDao.markQueueItemStatus(
            item.id,
            SyncState.failed,
            error: e.toString(),
            incrementRetry: true,
          );
          await _invoiceDao.updateSyncStatus(
            userId,
            item.entityId,
            SyncState.failed,
          );
          failed++;
        }
      }

      await _syncDao.insertBackupHistory(
        BackupRecord(
          id: _uuid.v4(),
          userId: userId,
          backupType: 'auto_sync',
          status: failed == 0 ? 'Completed' : 'Partial',
          itemsCount: succeeded,
          totalBytes: totalBytes,
          notes: failed == 0
              ? null
              : '$failed item(s) failed; queued for retry.',
          createdAt: DateTime.now().toUtc(),
          completedAt: DateTime.now().toUtc(),
        ),
      );

      await _syncDao.clearSyncedQueue(userId);

      return SyncResult(
        processed: succeeded + failed,
        succeeded: succeeded,
        failed: failed,
        message: failed == 0
            ? 'Synced $succeeded record(s) to cloud.'
            : 'Synced $succeeded, $failed failed (will retry).',
      );
    } finally {
      _isRunning = false;
    }
  }
}
