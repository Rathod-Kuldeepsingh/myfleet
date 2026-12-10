import 'package:sqflite/sqflite.dart';
import '../../../domain/entities/driver_payment.dart';
import '../database_helper.dart';

class DriverPaymentDao {
  final DatabaseHelper _dbHelper;

  DriverPaymentDao(this._dbHelper);

  Future<List<Driver>> getDrivers(String userId) async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      'drivers',
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'name ASC',
    );
    return rows.map(Driver.fromMap).toList();
  }

  Future<void> upsertDriver(Driver driver) async {
    final db = await _dbHelper.database;
    await db.insert(
      'drivers',
      driver.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteDriver(String userId, String driverId) async {
    final db = await _dbHelper.database;
    await db.delete(
      'drivers',
      where: 'user_id = ? AND id = ?',
      whereArgs: [userId, driverId],
    );
  }

  Future<List<Payment>> getPaymentsForInvoice(String userId, String invoiceId) async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      'payments',
      where: 'user_id = ? AND invoice_id = ?',
      whereArgs: [userId, invoiceId],
      orderBy: 'payment_date DESC',
    );
    return rows.map(Payment.fromMap).toList();
  }

  Future<void> insertPayment(Payment payment) async {
    final db = await _dbHelper.database;
    await db.insert(
      'payments',
      payment.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }
}
