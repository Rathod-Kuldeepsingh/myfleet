import 'dart:convert';
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';
import '../../../domain/entities/invoice.dart';
import '../../../domain/entities/vehicle.dart';
import '../database_helper.dart';

class InvoiceDao {
  final DatabaseHelper _dbHelper;
  final Uuid _uuid = const Uuid();

  InvoiceDao(this._dbHelper);

  Future<List<Invoice>> getInvoices(
    String userId, {
    String? searchQuery,
    String? paymentStatus,
    String? vehicleId,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    final db = await _dbHelper.database;
    final whereParts = <String>['user_id = ?', 'is_deleted = 0'];
    final args = <dynamic>[userId];

    if (paymentStatus != null && paymentStatus.isNotEmpty && paymentStatus != 'All') {
      whereParts.add('payment_status = ?');
      args.add(paymentStatus);
    }
    if (vehicleId != null && vehicleId.isNotEmpty) {
      whereParts.add('vehicle_id = ?');
      args.add(vehicleId);
    }
    if (startDate != null) {
      whereParts.add('invoice_date >= ?');
      args.add(startDate.toIso8601String());
    }
    if (endDate != null) {
      whereParts.add('invoice_date <= ?');
      args.add(endDate.toIso8601String());
    }
    if (searchQuery != null && searchQuery.trim().isNotEmpty) {
      final q = '%${searchQuery.trim()}%';
      whereParts.add(
        '(invoice_number LIKE ? OR customer_name LIKE ? OR vehicle_number LIKE ? OR guest_name LIKE ? OR trip_description LIKE ?)',
      );
      args.addAll([q, q, q, q, q]);
    }

    final rows = await db.query(
      'invoices',
      where: whereParts.join(' AND '),
      whereArgs: args,
      orderBy: 'invoice_date DESC, created_at DESC',
    );
    return rows.map(Invoice.fromMap).toList();
  }

  Future<Invoice?> getInvoiceById(String userId, String invoiceId) async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      'invoices',
      where: 'user_id = ? AND id = ? AND is_deleted = 0',
      whereArgs: [userId, invoiceId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return Invoice.fromMap(rows.first);
  }

  Future<String> generateNextInvoiceNumber(String userId) async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      'invoices',
      columns: ['invoice_number'],
      where: 'user_id = ?',
      whereArgs: [userId],
    );
    // Ignore legacy YYYYMM-prefixed numbers (e.g. 2026120002) so sequential numbering stays 1, 2, 3...
    final legacyDateNumberPattern = RegExp(r'^(19|20)\d{2}(0[1-9]|1[0-2])\d{3,}$');
    int maxNum = 0;
    for (final row in rows) {
      final raw = (row['invoice_number'] as String? ?? '').trim();
      if (legacyDateNumberPattern.hasMatch(raw)) continue;
      final parsed = int.tryParse(raw);
      if (parsed != null && parsed > maxNum) {
        maxNum = parsed;
      }
    }
    return '${maxNum + 1}';
  }

  Future<void> upsertInvoiceWithSync(Invoice invoice, {bool enqueuePdfUpload = false}) async {
    await _dbHelper.runInTransaction((txn) async {
      await txn.insert(
        'invoices',
        invoice.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      await txn.delete(
        'sync_queue',
        where: enqueuePdfUpload
            ? "user_id = ? AND entity_id = ? AND entity_type IN ('invoice', 'pdf') AND status IN ('Pending', 'Failed')"
            : "user_id = ? AND entity_id = ? AND entity_type = 'invoice' AND status IN ('Pending', 'Failed')",
        whereArgs: [invoice.userId, invoice.id],
      );
      await _enqueueSync(
        txn,
        userId: invoice.userId,
        entityType: 'invoice',
        entityId: invoice.id,
        operation: 'upsert',
        payload: invoice.toApiJson(),
      );
      if (enqueuePdfUpload && invoice.pdfPath != null && invoice.pdfPath!.isNotEmpty) {
        await _enqueueSync(
          txn,
          userId: invoice.userId,
          entityType: 'pdf',
          entityId: invoice.id,
          operation: 'upload_pdf',
          payload: {
            'invoice_id': invoice.id,
            'pdf_path': invoice.pdfPath,
            'invoice_number': invoice.invoiceNumber,
          },
        );
      }
    });
  }

  Future<int> requeueAllLocalPdfs(String userId) async {
    final invoices = await getInvoices(userId);
    final withPdf = invoices
        .where((inv) => inv.pdfPath != null && inv.pdfPath!.isNotEmpty)
        .toList();
    if (withPdf.isEmpty) return 0;

    await _dbHelper.runInTransaction((txn) async {
      for (final inv in withPdf) {
        await txn.delete(
          'sync_queue',
          where:
              "user_id = ? AND entity_id = ? AND entity_type = 'pdf' AND status IN ('Pending', 'Failed')",
          whereArgs: [userId, inv.id],
        );
        await _enqueueSync(
          txn,
          userId: userId,
          entityType: 'pdf',
          entityId: inv.id,
          operation: 'upload_pdf',
          payload: {
            'invoice_id': inv.id,
            'pdf_path': inv.pdfPath,
            'invoice_number': inv.invoiceNumber,
          },
        );
      }
    });
    return withPdf.length;
  }

  Future<void> updatePdfMetadata({
    required String userId,
    required String invoiceId,
    required String pdfPath,
    required int pdfSizeBytes,
    String? cloudPdfPath,
    SyncState? syncStatus,
  }) async {
    final db = await _dbHelper.database;
    final updates = <String, dynamic>{
      'pdf_path': pdfPath,
      'pdf_size_bytes': pdfSizeBytes,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    };
    if (cloudPdfPath != null) updates['cloud_pdf_path'] = cloudPdfPath;
    if (syncStatus != null) updates['sync_status'] = syncStatus.label;

    await db.update(
      'invoices',
      updates,
      where: 'user_id = ? AND id = ?',
      whereArgs: [userId, invoiceId],
    );
  }

  Future<void> updateSyncStatus(
    String userId,
    String invoiceId,
    SyncState state, {
    String? cloudPdfPath,
  }) async {
    final db = await _dbHelper.database;
    final updates = <String, dynamic>{'sync_status': state.label};
    if (cloudPdfPath != null) updates['cloud_pdf_path'] = cloudPdfPath;
    await db.update(
      'invoices',
      updates,
      where: 'user_id = ? AND id = ?',
      whereArgs: [userId, invoiceId],
    );
  }

  /// Removes the invoice locally from SQLite (and drops stale sync items),
  /// returning its local PDF path so the caller can delete it from disk,
  /// and queues a cloud delete sync operation.
  Future<String?> deleteInvoiceWithSync(String userId, String invoiceId) async {
    String? pdfPath;
    String? cloudPdfPath;
    final now = DateTime.now().toUtc().toIso8601String();
    await _dbHelper.runInTransaction((txn) async {
      final rows = await txn.query(
        'invoices',
        columns: ['pdf_path', 'cloud_pdf_path'],
        where: 'user_id = ? AND id = ?',
        whereArgs: [userId, invoiceId],
        limit: 1,
      );
      if (rows.isNotEmpty) {
        pdfPath = rows.first['pdf_path'] as String?;
        cloudPdfPath = rows.first['cloud_pdf_path'] as String?;
      }
      await txn.delete(
        'sync_queue',
        where: "user_id = ? AND entity_id = ? AND entity_type IN ('invoice', 'pdf')",
        whereArgs: [userId, invoiceId],
      );
      await txn.delete(
        'invoices',
        where: 'user_id = ? AND id = ?',
        whereArgs: [userId, invoiceId],
      );
      await _enqueueSync(
        txn,
        userId: userId,
        entityType: 'invoice',
        entityId: invoiceId,
        operation: 'delete',
        payload: {
          'id': invoiceId,
          'cloud_pdf_path': cloudPdfPath,
          'updated_at': now,
        },
      );
    });
    return pdfPath;
  }

  Future<bool> restoreFromCloud(Invoice invoice, {bool overwriteConflicts = false}) async {
    final db = await _dbHelper.database;
    final existing = await db.query(
      'invoices',
      where: 'user_id = ? AND id = ?',
      whereArgs: [invoice.userId, invoice.id],
      limit: 1,
    );
    if (existing.isNotEmpty && !overwriteConflicts) {
      final localUpdated = DateTime.parse(existing.first['updated_at'] as String);
      if (!invoice.updatedAt.isAfter(localUpdated)) {
        // Keep existing local pdfPath if cloud restore is only bringing back PDF path
        return false;
      }
    }
    final existingPdfPath =
        existing.isNotEmpty ? existing.first['pdf_path'] as String? : null;
    await db.insert(
      'invoices',
      invoice
          .copyWith(
            pdfPath: invoice.pdfPath ?? existingPdfPath,
            syncStatus: SyncState.synced,
          )
          .toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    return true;
  }

  Future<void> _enqueueSync(
    Transaction txn, {
    required String userId,
    required String entityType,
    required String entityId,
    required String operation,
    required Map<String, dynamic> payload,
  }) async {
    final now = DateTime.now().toUtc().toIso8601String();
    await txn.insert('sync_queue', {
      'id': _uuid.v4(),
      'user_id': userId,
      'entity_type': entityType,
      'entity_id': entityId,
      'operation': operation,
      'payload_json': jsonEncode(payload),
      'status': SyncState.pending.label,
      'retry_count': 0,
      'last_error': null,
      'created_at': now,
      'updated_at': now,
    });
  }
}
