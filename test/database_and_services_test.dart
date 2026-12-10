import 'dart:io';
import 'package:archive/archive_io.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myfleet/core/utils/date_filter.dart';
import 'package:myfleet/data/local/daos/dashboard_dao.dart';
import 'package:myfleet/data/local/daos/expense_dao.dart';
import 'package:myfleet/data/local/daos/invoice_dao.dart';
import 'package:myfleet/data/local/daos/sync_dao.dart';
import 'package:myfleet/data/local/daos/user_dao.dart';
import 'package:myfleet/data/local/daos/vehicle_dao.dart';
import 'package:myfleet/data/local/database_helper.dart';
import 'package:myfleet/data/remote/quickbill_api_service.dart';
import 'package:myfleet/core/network/api_client.dart';
import 'package:myfleet/domain/entities/expense.dart';
import 'package:myfleet/domain/entities/invoice.dart';
import 'package:myfleet/domain/entities/user_profile.dart';
import 'package:myfleet/domain/entities/vehicle.dart';
import 'package:myfleet/services/pdf_service.dart';
import 'package:myfleet/services/restore_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  late DatabaseHelper dbHelper;
  late UserDao userDao;
  late VehicleDao vehicleDao;
  late InvoiceDao invoiceDao;
  late ExpenseDao expenseDao;
  late SyncDao syncDao;
  late DashboardDao dashboardDao;

  const userA = '11111111-1111-4111-8111-111111111111';
  const userB = '22222222-2222-4222-8222-222222222222';

  setUp(() async {
    dbHelper = DatabaseHelper(
      customPath: inMemoryDatabasePath,
      customFactory: databaseFactoryFfi,
    );
    userDao = UserDao(dbHelper);
    vehicleDao = VehicleDao(dbHelper);
    invoiceDao = InvoiceDao(dbHelper);
    expenseDao = ExpenseDao(dbHelper);
    syncDao = SyncDao(dbHelper);
    dashboardDao = DashboardDao(dbHelper);

    final now = DateTime.now().toUtc();
    await userDao.upsertUser(
      UserProfile(
        id: userA,
        email: 'a@quickbill.test',
        fullName: 'Operator A',
        createdAt: now,
        updatedAt: now,
      ),
    );
    await userDao.upsertUser(
      UserProfile(
        id: userB,
        email: 'b@quickbill.test',
        fullName: 'Operator B',
        createdAt: now,
        updatedAt: now,
      ),
    );
  });

  tearDown(() async {
    await dbHelper.close();
  });

  test('SQLite isolates data per user and preserves records across user switches', () async {
    final now = DateTime.now().toUtc();
    final vA = Vehicle(
      id: 'veh-a-1',
      userId: userA,
      vehicleNumber: 'MH12AA1111',
      vehicleName: 'Innova',
      vehicleType: 'SUV',
      model: '2024',
      createdAt: now,
      updatedAt: now,
    );
    final vB = Vehicle(
      id: 'veh-b-1',
      userId: userB,
      vehicleNumber: 'MH14BB2222',
      vehicleName: 'Dzire',
      vehicleType: 'Sedan',
      model: '2023',
      createdAt: now,
      updatedAt: now,
    );

    await vehicleDao.upsertVehicleWithSync(vA);
    await vehicleDao.upsertVehicleWithSync(vB);

    final listA = await vehicleDao.getVehicles(userA);
    final listB = await vehicleDao.getVehicles(userB);

    expect(listA.length, 1);
    expect(listA.first.vehicleNumber, 'MH12AA1111');
    expect(listB.length, 1);
    expect(listB.first.vehicleNumber, 'MH14BB2222');

    // Sync queue also isolated per user
    expect(await syncDao.getPendingCount(userA), 1);
    expect(await syncDao.getPendingCount(userB), 1);
  });

  test('Dashboard calculates Completed Revenue, Total Expenses, Net Profit, and Pending', () async {
    final now = DateTime.now();
    const vehId = 'veh-dash-1';
    await vehicleDao.upsertVehicleWithSync(
      Vehicle(
        id: vehId,
        userId: userA,
        vehicleNumber: 'KA01AB9999',
        vehicleName: 'Crysta',
        vehicleType: 'SUV',
        model: '2025',
        createdAt: now,
        updatedAt: now,
      ),
    );

    await invoiceDao.upsertInvoiceWithSync(
      Invoice(
        id: 'inv-1',
        userId: userA,
        invoiceNumber: 'QB-001',
        invoiceDate: now,
        customerName: 'Acme Corp',
        customerAddress: 'Bengaluru',
        vehicleId: vehId,
        vehicleNumber: 'KA01AB9999',
        vehicleType: 'SUV',
        startDateTime: now.subtract(const Duration(hours: 5)),
        endDateTime: now,
        totalKm: 100,
        perKmRate: 20,
        totalAmount: 2500,
        paymentStatus: 'Completed',
        createdAt: now,
        updatedAt: now,
      ),
    );

    await invoiceDao.upsertInvoiceWithSync(
      Invoice(
        id: 'inv-2',
        userId: userA,
        invoiceNumber: 'QB-002',
        invoiceDate: now,
        customerName: 'Beta Ltd',
        customerAddress: 'Mysuru',
        vehicleId: vehId,
        vehicleNumber: 'KA01AB9999',
        vehicleType: 'SUV',
        startDateTime: now.subtract(const Duration(hours: 2)),
        endDateTime: now,
        totalKm: 50,
        perKmRate: 20,
        totalAmount: 1000,
        paymentStatus: 'Pending',
        createdAt: now,
        updatedAt: now,
      ),
    );

    await expenseDao.upsertExpenseWithSync(
      Expense(
        id: 'exp-1',
        userId: userA,
        vehicleId: vehId,
        vehicleNumber: 'KA01AB9999',
        category: 'Fuel',
        amount: 900,
        expenseDate: now,
        description: 'Diesel refill',
        createdAt: now,
        updatedAt: now,
      ),
    );

    final summary = await dashboardDao.getSummary(
      userA,
      DateRangeFilter.fromPreset(DashboardFilterPreset.thisMonth, now: now),
    );

    expect(summary.totalRevenue, 2500);
    expect(summary.totalExpenses, 900);
    expect(summary.netProfit, 1600);
    expect(summary.totalVehicles, 1);
    expect(summary.totalInvoices, 2);
    expect(summary.pendingPaymentsAmount, 1000);
    expect(summary.pendingPaymentsCount, 1);
  });

  test('PDF generator creates valid PDF bytes', () async {
    final now = DateTime.now();
    final pdfBytes = await PdfService().buildInvoicePdfBytes(
      Invoice(
        id: 'inv-pdf-1',
        userId: userA,
        invoiceNumber: 'QB-2026-0001',
        invoiceDate: now,
        customerName: 'Test Client',
        customerAddress: 'Mumbai',
        vehicleNumber: 'MH01XY1234',
        vehicleType: 'Sedan',
        startDateTime: now.subtract(const Duration(hours: 3)),
        endDateTime: now,
        totalKm: 80,
        perKmRate: 15,
        tollAndTax: 150,
        totalAmount: 1350,
        paymentStatus: 'Completed',
        createdAt: now,
        updatedAt: now,
      ),
    );
    expect(pdfBytes.length, greaterThan(500));
    expect(String.fromCharCodes(pdfBytes.take(4)), '%PDF');
  });

  test('RestoreService blocks ZIP Slip path traversal entries', () async {
    final tempDir = await Directory.systemTemp.createTemp('qb_zip_test_');
    try {
      final zipFile = File('${tempDir.path}/malicious.zip');
      final destDir = Directory('${tempDir.path}/dest')..createSync();

      final archive = Archive();
      archive.addFile(ArchiveFile('../../evil.pdf', 4, [1, 2, 3, 4]));
      final encoded = ZipEncoder().encode(archive);
      await zipFile.writeAsBytes(encoded);

      final restoreService = RestoreService(
        apiService: QuickBillApiService(
          ApiClient(tokenProvider: () async => null),
        ),
        vehicleDao: vehicleDao,
        invoiceDao: invoiceDao,
        expenseDao: expenseDao,
        pdfService: PdfService(),
      );

      await expectLater(
        () => restoreService.extractArchiveSecurely(
          zipFile: zipFile,
          destinationDir: destDir,
        ),
        throwsA(isA<SecurityException>()),
      );
    } finally {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    }
  });
}
