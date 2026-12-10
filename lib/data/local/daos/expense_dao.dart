import 'dart:convert';
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';
import '../../../domain/entities/expense.dart';
import '../../../domain/entities/vehicle.dart';
import '../database_helper.dart';

class ExpenseDao {
  final DatabaseHelper _dbHelper;
  final Uuid _uuid = const Uuid();

  ExpenseDao(this._dbHelper);

  Future<List<Expense>> getExpenses(
    String userId, {
    String? vehicleId,
    String? category,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    final db = await _dbHelper.database;
    final whereParts = <String>['user_id = ?', 'is_deleted = 0'];
    final args = <dynamic>[userId];

    if (vehicleId != null && vehicleId.isNotEmpty) {
      whereParts.add('vehicle_id = ?');
      args.add(vehicleId);
    }
    if (category != null && category.isNotEmpty && category != 'All') {
      whereParts.add('category = ?');
      args.add(category);
    }
    if (startDate != null) {
      whereParts.add('expense_date >= ?');
      args.add(startDate.toIso8601String());
    }
    if (endDate != null) {
      whereParts.add('expense_date <= ?');
      args.add(endDate.toIso8601String());
    }

    final rows = await db.query(
      'expenses',
      where: whereParts.join(' AND '),
      whereArgs: args,
      orderBy: 'expense_date DESC, created_at DESC',
    );
    return rows.map(Expense.fromMap).toList();
  }

  Future<void> upsertExpenseWithSync(Expense expense) async {
    await _dbHelper.runInTransaction((txn) async {
      await txn.insert(
        'expenses',
        expense.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      await _enqueueSync(
        txn,
        userId: expense.userId,
        entityType: 'expense',
        entityId: expense.id,
        operation: 'upsert',
        payload: expense.toApiJson(),
      );
    });
  }

  Future<void> deleteExpenseWithSync(String userId, String expenseId) async {
    final now = DateTime.now().toUtc().toIso8601String();
    await _dbHelper.runInTransaction((txn) async {
      await txn.delete(
        'sync_queue',
        where: "user_id = ? AND entity_id = ? AND entity_type = 'expense'",
        whereArgs: [userId, expenseId],
      );
      await txn.delete(
        'expenses',
        where: 'user_id = ? AND id = ?',
        whereArgs: [userId, expenseId],
      );
      await _enqueueSync(
        txn,
        userId: userId,
        entityType: 'expense',
        entityId: expenseId,
        operation: 'delete',
        payload: {'id': expenseId, 'updated_at': now},
      );
    });
  }

  Future<void> updateSyncStatus(String userId, String expenseId, SyncState state) async {
    final db = await _dbHelper.database;
    await db.update(
      'expenses',
      {'sync_status': state.label},
      where: 'user_id = ? AND id = ?',
      whereArgs: [userId, expenseId],
    );
  }

  Future<bool> restoreFromCloud(Expense expense, {bool overwriteConflicts = false}) async {
    final db = await _dbHelper.database;
    final existing = await db.query(
      'expenses',
      where: 'user_id = ? AND id = ?',
      whereArgs: [expense.userId, expense.id],
      limit: 1,
    );
    if (existing.isNotEmpty && !overwriteConflicts) {
      final localUpdated = DateTime.parse(existing.first['updated_at'] as String);
      if (!expense.updatedAt.isAfter(localUpdated)) {
        return false;
      }
    }
    await db.insert(
      'expenses',
      expense.copyWith(syncStatus: SyncState.synced).toMap(),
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
