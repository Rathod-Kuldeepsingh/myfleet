import 'package:sqflite/sqflite.dart';
import '../../../domain/entities/sync_backup.dart';
import '../../../domain/entities/vehicle.dart';
import '../database_helper.dart';

class SyncDao {
  final DatabaseHelper _dbHelper;

  SyncDao(this._dbHelper);

  Future<List<SyncQueueItem>> getPendingQueue(String userId) async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      'sync_queue',
      where: "user_id = ? AND status IN ('Pending', 'Failed')",
      whereArgs: [userId],
      orderBy: 'created_at ASC',
    );
    return rows.map(SyncQueueItem.fromMap).toList();
  }

  Future<List<SyncQueueItem>> getAllQueueItems(String userId) async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      'sync_queue',
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'created_at DESC',
      limit: 100,
    );
    return rows.map(SyncQueueItem.fromMap).toList();
  }

  Future<int> getPendingCount(String userId) async {
    final db = await _dbHelper.database;
    final rows = await db.rawQuery(
      "SELECT COUNT(*) as cnt FROM sync_queue WHERE user_id = ? AND status IN ('Pending', 'Failed', 'Syncing')",
      [userId],
    );
    return (rows.first['cnt'] as int?) ?? 0;
  }

  Future<void> markQueueItemStatus(
    String queueId,
    SyncState state, {
    String? error,
    bool incrementRetry = false,
  }) async {
    final db = await _dbHelper.database;
    final now = DateTime.now().toUtc().toIso8601String();
    if (incrementRetry) {
      await db.rawUpdate(
        'UPDATE sync_queue SET status = ?, last_error = ?, retry_count = retry_count + 1, updated_at = ? WHERE id = ?',
        [state.label, error, now, queueId],
      );
    } else {
      await db.update(
        'sync_queue',
        {
          'status': state.label,
          'last_error': error,
          'updated_at': now,
        },
        where: 'id = ?',
        whereArgs: [queueId],
      );
    }
  }

  Future<void> clearSyncedQueue(String userId) async {
    final db = await _dbHelper.database;
    await db.delete(
      'sync_queue',
      where: "user_id = ? AND status = 'Synced'",
      whereArgs: [userId],
    );
  }

  Future<void> insertBackupHistory(BackupRecord record) async {
    final db = await _dbHelper.database;
    await db.insert(
      'backup_history',
      record.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<BackupRecord>> getBackupHistory(String userId) async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      'backup_history',
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'created_at DESC',
      limit: 50,
    );
    return rows.map(BackupRecord.fromMap).toList();
  }

  Future<void> deleteBackupHistoryItem(String userId, String recordId) async {
    final db = await _dbHelper.database;
    await db.delete(
      'backup_history',
      where: 'user_id = ? AND id = ?',
      whereArgs: [userId, recordId],
    );
  }

  Future<void> clearBackupHistory(String userId) async {
    final db = await _dbHelper.database;
    await db.delete(
      'backup_history',
      where: 'user_id = ?',
      whereArgs: [userId],
    );
  }
}
