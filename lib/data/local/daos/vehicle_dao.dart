import 'dart:convert';
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';
import '../../../domain/entities/vehicle.dart';
import '../database_helper.dart';

class VehicleDao {
  final DatabaseHelper _dbHelper;
  final Uuid _uuid = const Uuid();

  VehicleDao(this._dbHelper);

  Future<List<Vehicle>> getVehicles(String userId) async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      'vehicles',
      where: 'user_id = ? AND is_deleted = 0',
      whereArgs: [userId],
      orderBy: 'created_at DESC',
    );
    return rows.map(Vehicle.fromMap).toList();
  }

  Future<Vehicle?> getVehicleById(String userId, String vehicleId) async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      'vehicles',
      where: 'user_id = ? AND id = ? AND is_deleted = 0',
      whereArgs: [userId, vehicleId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return Vehicle.fromMap(rows.first);
  }

  Future<void> upsertVehicleWithSync(Vehicle vehicle) async {
    await _dbHelper.runInTransaction((txn) async {
      await txn.insert(
        'vehicles',
        vehicle.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      await _enqueueSync(
        txn,
        userId: vehicle.userId,
        entityType: 'vehicle',
        entityId: vehicle.id,
        operation: 'upsert',
        payload: vehicle.toApiJson(),
      );
    });
  }

  Future<void> deleteVehicleWithSync(String userId, String vehicleId) async {
    final now = DateTime.now().toUtc().toIso8601String();
    await _dbHelper.runInTransaction((txn) async {
      await txn.delete(
        'sync_queue',
        where: "user_id = ? AND entity_id = ? AND entity_type = 'vehicle'",
        whereArgs: [userId, vehicleId],
      );
      await txn.delete(
        'vehicles',
        where: 'user_id = ? AND id = ?',
        whereArgs: [userId, vehicleId],
      );
      await _enqueueSync(
        txn,
        userId: userId,
        entityType: 'vehicle',
        entityId: vehicleId,
        operation: 'delete',
        payload: {'id': vehicleId, 'updated_at': now},
      );
    });
  }

  Future<void> updateSyncStatus(String userId, String vehicleId, SyncState state) async {
    final db = await _dbHelper.database;
    await db.update(
      'vehicles',
      {'sync_status': state.label},
      where: 'user_id = ? AND id = ?',
      whereArgs: [userId, vehicleId],
    );
  }

  /// Restores vehicle from cloud without overwriting newer local edits unless [overwriteConflicts] is true.
  Future<bool> restoreFromCloud(Vehicle vehicle, {bool overwriteConflicts = false}) async {
    final db = await _dbHelper.database;
    final existing = await db.query(
      'vehicles',
      where: 'user_id = ? AND id = ?',
      whereArgs: [vehicle.userId, vehicle.id],
      limit: 1,
    );
    if (existing.isNotEmpty && !overwriteConflicts) {
      final localUpdated = DateTime.parse(existing.first['updated_at'] as String);
      if (!vehicle.updatedAt.isAfter(localUpdated)) {
        return false;
      }
    }
    await db.insert(
      'vehicles',
      vehicle.copyWith(syncStatus: SyncState.synced).toMap(),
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
