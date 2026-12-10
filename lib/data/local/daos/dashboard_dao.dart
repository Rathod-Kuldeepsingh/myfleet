import 'package:intl/intl.dart';
import '../../../core/utils/date_filter.dart';
import '../../../domain/entities/dashboard_summary.dart';
import '../../../domain/entities/invoice.dart';
import '../database_helper.dart';

class DashboardDao {
  final DatabaseHelper _dbHelper;

  DashboardDao(this._dbHelper);

  Future<DashboardSummary> getSummary(String userId, DateRangeFilter filter) async {
    final db = await _dbHelper.database;
    final startIso = filter.start.toIso8601String();
    final endIso = filter.end.toIso8601String();

    // Total Revenue = Sum of Completed Invoice Amounts in range
    final revRows = await db.rawQuery(
      '''
      SELECT COALESCE(SUM(total_amount), 0) as total_rev,
             COUNT(*) as total_cnt
      FROM invoices
      WHERE user_id = ? AND is_deleted = 0
        AND invoice_date >= ? AND invoice_date <= ?
      ''',
      [userId, startIso, endIso],
    );

    final completedRevRows = await db.rawQuery(
      '''
      SELECT COALESCE(SUM(total_amount), 0) as completed_rev
      FROM invoices
      WHERE user_id = ? AND is_deleted = 0
        AND payment_status = 'Completed'
        AND invoice_date >= ? AND invoice_date <= ?
      ''',
      [userId, startIso, endIso],
    );

    final pendingRows = await db.rawQuery(
      '''
      SELECT COALESCE(SUM(total_amount), 0) as pending_amt,
             COUNT(*) as pending_cnt
      FROM invoices
      WHERE user_id = ? AND is_deleted = 0
        AND payment_status IN ('Pending', 'Partial')
        AND invoice_date >= ? AND invoice_date <= ?
      ''',
      [userId, startIso, endIso],
    );

    // Total Expenses = Sum of All Expenses in range
    final expRows = await db.rawQuery(
      '''
      SELECT COALESCE(SUM(amount), 0) as total_exp
      FROM expenses
      WHERE user_id = ? AND is_deleted = 0
        AND expense_date >= ? AND expense_date <= ?
      ''',
      [userId, startIso, endIso],
    );

    // Total active vehicles
    final vehCountRows = await db.rawQuery(
      'SELECT COUNT(*) as veh_cnt FROM vehicles WHERE user_id = ? AND is_deleted = 0',
      [userId],
    );

    // Monthly series (Revenue vs Expenses grouped by YYYY-MM)
    final monthlyInvRows = await db.rawQuery(
      '''
      SELECT substr(invoice_date, 1, 7) as ym,
             COALESCE(SUM(CASE WHEN payment_status = 'Completed' THEN total_amount ELSE 0 END), 0) as rev
      FROM invoices
      WHERE user_id = ? AND is_deleted = 0
        AND invoice_date >= ? AND invoice_date <= ?
      GROUP BY ym
      ORDER BY ym ASC
      ''',
      [userId, startIso, endIso],
    );

    final monthlyExpRows = await db.rawQuery(
      '''
      SELECT substr(expense_date, 1, 7) as ym,
             COALESCE(SUM(amount), 0) as exp
      FROM expenses
      WHERE user_id = ? AND is_deleted = 0
        AND expense_date >= ? AND expense_date <= ?
      GROUP BY ym
      ORDER BY ym ASC
      ''',
      [userId, startIso, endIso],
    );

    final monthMap = <String, ({double rev, double exp})>{};
    for (final r in monthlyInvRows) {
      final ym = r['ym'] as String;
      final rev = (r['rev'] as num).toDouble();
      monthMap[ym] = (rev: rev, exp: 0);
    }
    for (final r in monthlyExpRows) {
      final ym = r['ym'] as String;
      final exp = (r['exp'] as num).toDouble();
      final existing = monthMap[ym];
      monthMap[ym] = (rev: existing?.rev ?? 0, exp: exp);
    }

    final sortedMonths = monthMap.keys.toList()..sort();
    final monthFmt = DateFormat('MMM yy');
    final monthlySeries = sortedMonths.map((ym) {
      final parts = ym.split('-');
      final dt = DateTime(int.parse(parts[0]), int.parse(parts[1]), 1);
      final data = monthMap[ym]!;
      return MonthlyFinancialPoint(
        monthKey: ym,
        label: monthFmt.format(dt),
        revenue: data.rev,
        expenses: data.exp,
      );
    }).toList();

    // Vehicle-wise Earnings & Expenses
    final vehRows = await db.query(
      'vehicles',
      where: 'user_id = ? AND is_deleted = 0',
      whereArgs: [userId],
    );

    final vehInvAgg = await db.rawQuery(
      '''
      SELECT vehicle_id,
             COALESCE(SUM(CASE WHEN payment_status = 'Completed' THEN total_amount ELSE 0 END), 0) as rev,
             COUNT(*) as cnt
      FROM invoices
      WHERE user_id = ? AND is_deleted = 0
        AND vehicle_id IS NOT NULL
        AND invoice_date >= ? AND invoice_date <= ?
      GROUP BY vehicle_id
      ''',
      [userId, startIso, endIso],
    );

    final vehExpAgg = await db.rawQuery(
      '''
      SELECT vehicle_id,
             COALESCE(SUM(amount), 0) as exp
      FROM expenses
      WHERE user_id = ? AND is_deleted = 0
        AND vehicle_id IS NOT NULL
        AND expense_date >= ? AND expense_date <= ?
      GROUP BY vehicle_id
      ''',
      [userId, startIso, endIso],
    );

    final invByVeh = <String, ({double rev, int cnt})>{
      for (final r in vehInvAgg)
        r['vehicle_id'] as String: (
          rev: (r['rev'] as num).toDouble(),
          cnt: (r['cnt'] as int),
        ),
    };
    final expByVeh = <String, double>{
      for (final r in vehExpAgg)
        r['vehicle_id'] as String: (r['exp'] as num).toDouble(),
    };

    final vehicleEarnings = vehRows.map((v) {
      final id = v['id'] as String;
      final invInfo = invByVeh[id];
      return VehicleFinancialSummary(
        vehicleId: id,
        vehicleNumber: v['vehicle_number'] as String,
        vehicleName: v['vehicle_name'] as String,
        revenue: invInfo?.rev ?? 0,
        expenses: expByVeh[id] ?? 0,
        invoiceCount: invInfo?.cnt ?? 0,
      );
    }).toList()
      ..sort((a, b) => b.revenue.compareTo(a.revenue));

    // Recent invoices
    final recentRows = await db.query(
      'invoices',
      where: 'user_id = ? AND is_deleted = 0',
      whereArgs: [userId],
      orderBy: 'invoice_date DESC, created_at DESC',
      limit: 5,
    );

    return DashboardSummary(
      totalRevenue: (completedRevRows.first['completed_rev'] as num).toDouble(),
      totalExpenses: (expRows.first['total_exp'] as num).toDouble(),
      totalVehicles: (vehCountRows.first['veh_cnt'] as int?) ?? 0,
      totalInvoices: (revRows.first['total_cnt'] as int?) ?? 0,
      pendingPaymentsAmount: (pendingRows.first['pending_amt'] as num).toDouble(),
      pendingPaymentsCount: (pendingRows.first['pending_cnt'] as int?) ?? 0,
      monthlySeries: monthlySeries,
      vehicleEarnings: vehicleEarnings,
      recentInvoices: recentRows.map(Invoice.fromMap).toList(),
    );
  }
}
