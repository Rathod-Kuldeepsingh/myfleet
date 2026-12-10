import 'package:sqflite/sqflite.dart';
import '../../../domain/entities/user_profile.dart';
import '../database_helper.dart';

class UserDao {
  final DatabaseHelper _dbHelper;

  UserDao(this._dbHelper);

  Future<void> upsertUser(UserProfile profile) async {
    final db = await _dbHelper.database;
    await db.insert(
      'users',
      profile.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<UserProfile?> getUserById(String userId) async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      'users',
      where: 'id = ?',
      whereArgs: [userId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return UserProfile.fromMap(rows.first);
  }

  Future<void> updateQuotaAndRetention({
    required String userId,
    int? cloudQuotaBytes,
    bool? autoRetentionEnabled,
  }) async {
    final db = await _dbHelper.database;
    final updates = <String, dynamic>{
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    };
    if (cloudQuotaBytes != null) updates['cloud_quota_bytes'] = cloudQuotaBytes;
    if (autoRetentionEnabled != null) {
      updates['auto_retention_enabled'] = autoRetentionEnabled ? 1 : 0;
    }
    await db.update('users', updates, where: 'id = ?', whereArgs: [userId]);
  }
}
