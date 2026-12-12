import 'dart:io';
import 'package:archive/archive_io.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myfleet/core/utils/date_filter.dart';
import 'package:myfleet/core/utils/formatters.dart';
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
import 'package:myfleet/domain/entities/sync_backup.dart';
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

  test('InvoiceDao auto-generates sequential invoice numbers starting at 1', () async {
    final now = DateTime.now();
    // Legacy date-prefixed numbers (e.g. QB-202612-0001 or 2026120002) must be ignored
    await invoiceDao.upsertInvoiceWithSync(
      Invoice(
        id: 'inv-legacy-1',
        userId: userA,
        invoiceNumber: 'QB-202612-0001',
        invoiceDate: now,
        customerName: 'Legacy Prefix',
        customerAddress: 'City',
        vehicleNumber: 'MH12AA1111',
        vehicleType: 'Sedan',
        startDateTime: now,
        endDateTime: now,
        totalKm: 10,
        perKmRate: 15,
        totalAmount: 150,
        createdAt: now,
        updatedAt: now,
      ),
    );
    await invoiceDao.upsertInvoiceWithSync(
      Invoice(
        id: 'inv-legacy-2',
        userId: userA,
        invoiceNumber: '2026120002',
        invoiceDate: now,
        customerName: 'Legacy Digits',
        customerAddress: 'City',
        vehicleNumber: 'MH12AA1111',
        vehicleType: 'Sedan',
        startDateTime: now,
        endDateTime: now,
        totalKm: 10,
        perKmRate: 15,
        totalAmount: 150,
        createdAt: now,
        updatedAt: now,
      ),
    );
    expect(await invoiceDao.generateNextInvoiceNumber(userA), '1');

    await invoiceDao.upsertInvoiceWithSync(
      Invoice(
        id: 'inv-seq-1',
        userId: userA,
        invoiceNumber: '1',
        invoiceDate: now,
        customerName: 'First',
        customerAddress: 'City',
        vehicleNumber: 'MH12AA1111',
        vehicleType: 'Sedan',
        startDateTime: now,
        endDateTime: now,
        totalKm: 10,
        perKmRate: 15,
        totalAmount: 150,
        createdAt: now,
        updatedAt: now,
      ),
    );
    expect(await invoiceDao.generateNextInvoiceNumber(userA), '2');
    // User B remains isolated and starts at 1
    expect(await invoiceDao.generateNextInvoiceNumber(userB), '1');
  });

  test('InvoiceDao.deleteInvoiceWithSync deletes SQLite row, local PDF, and queues cloud delete', () async {
    final now = DateTime.now();
    final tempDir = await Directory.systemTemp.createTemp('qb_del_test_');
    try {
      final pdfFile = File('${tempDir.path}/1_inv-del-1.pdf');
      await pdfFile.writeAsBytes([0x25, 0x50, 0x44, 0x46]);
      await invoiceDao.upsertInvoiceWithSync(
        Invoice(
          id: 'inv-del-1',
          userId: userA,
          invoiceNumber: '1',
          invoiceDate: now,
          customerName: 'Delete Me',
          customerAddress: 'City',
          vehicleNumber: 'MH12AA1111',
          vehicleType: 'Sedan',
          startDateTime: now,
          endDateTime: now,
          totalKm: 10,
          perKmRate: 15,
          totalAmount: 150,
          pdfPath: pdfFile.path,
          pdfSizeBytes: 4,
          createdAt: now,
          updatedAt: now,
        ),
        enqueuePdfUpload: true,
      );

      final returnedPdfPath = await invoiceDao.deleteInvoiceWithSync(userA, 'inv-del-1');
      expect(returnedPdfPath, pdfFile.path);
      await PdfService().deleteInvoicePdfFile(userA, 'inv-del-1', explicitPath: returnedPdfPath);

      expect(await pdfFile.exists(), isFalse);
      expect(await invoiceDao.getInvoiceById(userA, 'inv-del-1'), isNull);
      expect(await invoiceDao.generateNextInvoiceNumber(userA), '1');

      final pending = await syncDao.getPendingQueue(userA);
      final delItems = pending.where((q) => q.entityId == 'inv-del-1').toList();
      expect(delItems.length, 1);
      expect(delItems.first.entityType, 'invoice');
      expect(delItems.first.operation, 'delete');

      // Vehicle & Expense deletions also drop local row + stale upserts and queue cloud delete
      await vehicleDao.upsertVehicleWithSync(
        Vehicle(
          id: 'veh-del-1',
          userId: userA,
          vehicleNumber: 'GJ01ZZ0001',
          vehicleName: 'Swift',
          vehicleType: 'Hatchback',
          model: '2024',
          createdAt: now,
          updatedAt: now,
        ),
      );
      await expenseDao.upsertExpenseWithSync(
        Expense(
          id: 'exp-del-1',
          userId: userA,
          vehicleId: 'veh-del-1',
          vehicleNumber: 'GJ01ZZ0001',
          category: 'Fuel',
          amount: 500,
          expenseDate: now,
          description: 'Petrol',
          createdAt: now,
          updatedAt: now,
        ),
      );

      await vehicleDao.deleteVehicleWithSync(userA, 'veh-del-1');
      await expenseDao.deleteExpenseWithSync(userA, 'exp-del-1');

      expect(await vehicleDao.getVehicles(userA), isEmpty);
      expect(await expenseDao.getExpenses(userA), isEmpty);

      final pendingAfter = await syncDao.getPendingQueue(userA);
      final vehDel = pendingAfter.where((q) => q.entityId == 'veh-del-1').toList();
      final expDel = pendingAfter.where((q) => q.entityId == 'exp-del-1').toList();
      expect(vehDel.single.operation, 'delete');
      expect(expDel.single.operation, 'delete');
    } finally {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    }
  });

  test('SyncDao deletes single backup history entry and clears per-user backup history', () async {
    final now = DateTime.now();
    await syncDao.insertBackupHistory(
      BackupRecord(
        id: 'bk-a1',
        userId: userA,
        backupType: 'auto_sync',
        status: 'Completed',
        itemsCount: 2,
        totalBytes: 1024,
        createdAt: now.subtract(const Duration(minutes: 2)),
      ),
    );
    await syncDao.insertBackupHistory(
      BackupRecord(
        id: 'bk-a2',
        userId: userA,
        backupType: 'auto_sync',
        status: 'Partial',
        createdAt: now.subtract(const Duration(minutes: 1)),
      ),
    );
    await syncDao.insertBackupHistory(
      BackupRecord(
        id: 'bk-b1',
        userId: userB,
        backupType: 'manual',
        status: 'Completed',
        createdAt: now,
      ),
    );

    expect((await syncDao.getBackupHistory(userA)).length, 2);
    expect((await syncDao.getBackupHistory(userB)).length, 1);

    // Deleting another user's record id must not affect userB
    await syncDao.deleteBackupHistoryItem(userA, 'bk-b1');
    expect((await syncDao.getBackupHistory(userB)).length, 1);

    // Delete single record for userA
    await syncDao.deleteBackupHistoryItem(userA, 'bk-a1');
    final afterSingle = await syncDao.getBackupHistory(userA);
    expect(afterSingle.length, 1);
    expect(afterSingle.single.id, 'bk-a2');

    // Clear all backup history for userA without touching userB
    await syncDao.clearBackupHistory(userA);
    expect(await syncDao.getBackupHistory(userA), isEmpty);
    expect((await syncDao.getBackupHistory(userB)).single.id, 'bk-b1');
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

    // Custom date range filtering on ExpenseDao
    final olderExpDate = now.subtract(const Duration(days: 15));
    await expenseDao.upsertExpenseWithSync(
      Expense(
        id: 'exp-old',
        userId: userA,
        vehicleId: vehId,
        vehicleNumber: 'KA01AB9999',
        category: 'Toll',
        amount: 200,
        expenseDate: olderExpDate,
        description: 'Highway toll',
        createdAt: olderExpDate,
        updatedAt: olderExpDate,
      ),
    );
    final recentOnly = await expenseDao.getExpenses(
      userA,
      startDate: now.subtract(const Duration(days: 2)),
      endDate: now.add(const Duration(days: 1)),
    );
    expect(recentOnly.map((e) => e.id).toList(), ['exp-1']);
  });

  test('PDF generator creates valid PDF bytes for Intercity & Local duties and amount in words', () async {
    expect(
      Formatters.amountInWords(3773),
      'Three Thousand Seven Hundred Seventy Three Rupees Only',
    );
    final now = DateTime.now();
    final pdfBytes = await PdfService().buildInvoicePdfBytes(
      Invoice(
        id: 'inv-pdf-1',
        userId: userA,
        invoiceNumber: '125',
        invoiceDate: now,
        customerName: 'Jasraj Legal',
        customerAddress: 'Ahmedabad to Patan',
        bookedBy: 'Mr. Patel',
        guestName: 'Mr Adv Arjun Patel',
        vehicleNumber: 'GJ01LT0283',
        vehicleType: 'Sedan',
        dutyType: 'Intercity',
        tripDescription: 'Patan',
        startDateTime: now.subtract(const Duration(hours: 12, minutes: 15)),
        endDateTime: now,
        totalKm: 271,
        perKmRate: 13,
        dailyAllowance: 250,
        totalAmount: 3773,
        paymentStatus: 'Completed',
        createdAt: now,
        updatedAt: now,
      ),
    );
    expect(pdfBytes.length, greaterThan(500));
    expect(String.fromCharCodes(pdfBytes.take(4)), '%PDF');

    final localBlankSigPdf = await PdfService().buildInvoicePdfBytes(
      Invoice(
        id: 'inv-pdf-2',
        userId: userA,
        invoiceNumber: '126',
        invoiceDate: now,
        customerName: 'Local Client',
        customerAddress: 'Surat',
        vehicleNumber: 'GJ01AA1234',
        vehicleType: 'Sedan',
        dutyType: 'Local',
        tripDescription: 'Nestle Plant Local',
        startDateTime: now.subtract(const Duration(hours: 8)),
        endDateTime: now,
        totalKm: 109,
        localBaseFare: 1650,
        dailyAllowance: 250,
        extraKm: 29,
        perKmRate: 11,
        extraHours: 5.5,
        extraHourRate: 80,
        totalAmount: 2659,
        createdAt: now,
        updatedAt: now,
      ),
      signatureMode: SignatureDisplayMode.none,
    );
    expect(localBlankSigPdf.length, greaterThan(500));
    expect(String.fromCharCodes(localBlankSigPdf.take(4)), '%PDF');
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

  test('PdfService resolves PDF when iOS container path changes', () async {
    final tempDocs = await Directory.systemTemp.createTemp('qb_ios_container_');
    try {
      final pdfSvc = PdfService(documentsDirectoryProvider: () async => tempDocs);
      final now = DateTime.now();
      final invoice = Invoice(
        id: '08b19b17-9ee9-4d1d-8e95-7b5adcb782a1',
        userId: userA,
        invoiceNumber: '3',
        invoiceDate: now,
        customerName: 'Relocated Customer',
        customerAddress: 'Surat',
        vehicleNumber: 'GJ01LT0283',
        vehicleType: 'Sedan',
        startDateTime: now.subtract(const Duration(hours: 2)),
        endDateTime: now,
        totalKm: 20,
        perKmRate: 15,
        totalAmount: 300,
        createdAt: now,
        updatedAt: now,
      );

      final saved = await pdfSvc.saveInvoicePdf(invoice);
      expect(await File(saved.path).exists(), isTrue);

      const staleContainerPath =
          '/Containers/Data/Application/OLD-UUID/Documents/quickbill_pdfs/user-a/3_08b19b17-9ee9-4d1d-8e95-7b5adcb782a1.pdf';
      final resolved = await pdfSvc.resolveInvoicePdfFile(
        userA,
        invoice.id,
        storedPath: staleContainerPath,
        invoiceNumber: invoice.invoiceNumber,
      );
      expect(resolved, isNotNull);
      expect(resolved!.path, saved.path);
    } finally {
      if (await tempDocs.exists()) {
        await tempDocs.delete(recursive: true);
      }
    }
  });
}
