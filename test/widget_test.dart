import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lottie/lottie.dart';
import 'package:myfleet/app.dart';
import 'package:myfleet/core/utils/responsive.dart';
import 'package:myfleet/data/local/daos/invoice_dao.dart';
import 'package:myfleet/data/local/daos/sync_dao.dart';
import 'package:myfleet/data/remote/supabase_auth_service.dart';
import 'package:myfleet/domain/entities/dashboard_summary.dart';
import 'package:myfleet/domain/entities/expense.dart';
import 'package:myfleet/domain/entities/invoice.dart';
import 'package:myfleet/domain/entities/storage_restore.dart';
import 'package:myfleet/domain/entities/sync_backup.dart';
import 'package:myfleet/domain/entities/user_profile.dart';
import 'package:myfleet/domain/entities/vehicle.dart';
import 'package:myfleet/presentation/providers/app_providers.dart';
import 'package:myfleet/presentation/providers/auth_provider.dart';
import 'package:myfleet/presentation/providers/fleet_providers.dart';
import 'package:myfleet/presentation/screens/auth/login_screen.dart';
import 'package:myfleet/presentation/screens/auth/register_screen.dart';
import 'package:myfleet/presentation/screens/invoices/invoice_detail_screen.dart';
import 'package:myfleet/presentation/screens/invoices/invoice_form_screen.dart';
import 'package:myfleet/presentation/screens/settings/settings_screen.dart';
import 'package:myfleet/presentation/screens/settings/sync_status_screen.dart';
import 'package:myfleet/presentation/screens/splash/splash_screen.dart';
import 'package:myfleet/presentation/widgets/app_shell.dart';

class _TestAuthNotifier extends AuthNotifier {
  _TestAuthNotifier(UserProfile user) : super(_FakeAuthService(user)) {
    state = AuthState(user: user, isLoading: false);
  }
}

class _FakeAuthService implements SupabaseAuthService {
  final UserProfile? restoredUser;
  _FakeAuthService([this.restoredUser]);

  @override
  bool get isCloudAuthEnabled => false;

  @override
  Future<String?> getAccessToken() async => null;

  @override
  Future<UserProfile?> restoreSession() async => restoredUser;

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FakeInvoiceDao implements InvoiceDao {
  @override
  Future<String> generateNextInvoiceNumber(String userId) async => '1';

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FakeSyncDao implements SyncDao {
  final List<String> deletedHistoryIds = [];

  @override
  Future<void> deleteBackupHistoryItem(String userId, String recordId) async {
    deletedHistoryIds.add(recordId);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _SampleVehiclesNotifier extends VehiclesNotifier {
  @override
  Future<List<Vehicle>> build() async {
    final now = DateTime.now();
    return [
      Vehicle(
        id: 'veh-1',
        userId: 'test-user-id',
        vehicleNumber: 'MH12AB1234',
        vehicleName: 'Tempo Traveller Luxury Executive 17 Seater',
        vehicleType: 'Tempo Traveller',
        model: '2025',
        createdAt: now,
        updatedAt: now,
      ),
    ];
  }
}

class _EmptyVehiclesNotifier extends VehiclesNotifier {
  @override
  Future<List<Vehicle>> build() async => [];
}

class _EmptyInvoicesNotifier extends InvoicesNotifier {
  @override
  Future<List<Invoice>> build() async => [];
}

class _SampleInvoicesNotifier extends InvoicesNotifier {
  @override
  Future<List<Invoice>> build() async {
    final now = DateTime.now();
    return [
      Invoice(
        id: 'inv-hero-1',
        userId: 'test-user-id',
        invoiceNumber: '125',
        invoiceDate: now,
        customerName: 'Jasraj Legal',
        customerAddress: 'Ahmedabad to Patan',
        vehicleNumber: 'GJ01LT0283',
        vehicleType: 'Sedan',
        dutyType: 'Intercity',
        tripDescription: 'Patan',
        startDateTime: now.subtract(const Duration(hours: 6)),
        endDateTime: now,
        totalKm: 271,
        perKmRate: 13,
        dailyAllowance: 250,
        totalAmount: 3773,
        paymentStatus: 'Completed',
        pdfPath: '/tmp/quickbill_pdfs/test-user-id/125_inv-hero-1.pdf',
        pdfSizeBytes: 5120,
        createdAt: now,
        updatedAt: now,
      ),
    ];
  }
}

class _EmptyExpensesNotifier extends ExpensesNotifier {
  @override
  Future<List<Expense>> build() async => [];
}

void main() {
  testWidgets('QuickBill displays Lottie SplashScreen then transitions to LoginScreen', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: QuickBillApp(
          splashDuration: Duration(milliseconds: 500),
        ),
      ),
    );

    expect(find.byType(SplashScreen), findsOneWidget);
    expect(find.byType(Lottie), findsOneWidget);
    expect(find.text('QuickBill'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();

    expect(find.byType(SplashScreen), findsNothing);
    expect(find.text('Sign In'), findsOneWidget);
    expect(find.byType(TextFormField), findsNWidgets(2));
  });

  testWidgets('MediaQuery responsive helpers adapt across phone and tablet widths', (
    WidgetTester tester,
  ) async {
    late bool compactPhone;
    late int colsPhone;
    late bool expandedTablet;
    late int colsTablet;

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(size: Size(390, 844)),
        child: Builder(
          builder: (context) {
            compactPhone = context.isCompact;
            colsPhone = context.gridColumns(compact: 2, medium: 3, expanded: 4);
            return const SizedBox.shrink();
          },
        ),
      ),
    );

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(size: Size(1024, 768)),
        child: Builder(
          builder: (context) {
            expandedTablet = context.isExpanded;
            colsTablet = context.gridColumns(compact: 2, medium: 3, expanded: 4);
            return const SizedBox.shrink();
          },
        ),
      ),
    );

    expect(compactPhone, isTrue);
    expect(colsPhone, 2);
    expect(expandedTablet, isTrue);
    expect(colsTablet, 4);
  });

  testWidgets('SettingsScreen renders without overflow on narrow 360px phone screen', (
    WidgetTester tester,
  ) async {
    final now = DateTime.now();
    final testUser = UserProfile(
      id: 'test-user-id',
      email: 'kuldeepsinghrathod.22.imca@iict.indusuni.ac.in',
      fullName: 'Fleet Manager',
      createdAt: now,
      updatedAt: now,
    );

    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authServiceProvider.overrideWithValue(_FakeAuthService()),
          authProvider.overrideWith((ref) => _TestAuthNotifier(testUser)),
          syncStatusProvider.overrideWith(
            (ref) async => const SyncStatusOverview(
              pendingCount: 0,
              queueItems: [],
              history: [],
            ),
          ),
          storageInfoProvider.overrideWith(
            (ref) async => const StorageInfo(
              cloudStorageUsedBytes: 0,
              cloudQuotaBytes: 500 * 1024 * 1024,
              pdfCount: 0,
              zipArchiveCount: 0,
              localStorageUsedBytes: 0,
              cloudBackupStatus: 'Synced',
            ),
          ),
        ],
        child: const MaterialApp(
          home: SettingsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Settings'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Theme Mode'), 200);
    expect(find.text('Theme Mode'), findsOneWidget);
    expect(find.text('Auto'), findsOneWidget);
    expect(find.text('Light'), findsOneWidget);
    expect(find.text('Dark'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Logout Account'), 200);
    expect(find.text('Logout Account'), findsOneWidget);
  });

  testWidgets('AppShell uses NavigationBar on phone and NavigationRail on tablet', (
    WidgetTester tester,
  ) async {
    final now = DateTime.now();
    final testUser = UserProfile(
      id: 'test-user-id',
      email: 'fleet@quickbill.app',
      fullName: 'Fleet Manager',
      createdAt: now,
      updatedAt: now,
    );

    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authServiceProvider.overrideWithValue(_FakeAuthService()),
          authProvider.overrideWith((ref) => _TestAuthNotifier(testUser)),
          vehiclesProvider.overrideWith(_EmptyVehiclesNotifier.new),
          invoicesProvider.overrideWith(_EmptyInvoicesNotifier.new),
          expensesProvider.overrideWith(_EmptyExpensesNotifier.new),
          dashboardSummaryProvider.overrideWith(
            (ref) async => DashboardSummary.empty,
          ),
          syncStatusProvider.overrideWith(
            (ref) async => const SyncStatusOverview(
              pendingCount: 0,
              queueItems: [],
              history: [],
            ),
          ),
          storageInfoProvider.overrideWith(
            (ref) async => const StorageInfo(
              cloudStorageUsedBytes: 0,
              cloudQuotaBytes: 500 * 1024 * 1024,
              pdfCount: 0,
              zipArchiveCount: 0,
              localStorageUsedBytes: 0,
              cloudBackupStatus: 'Synced',
            ),
          ),
        ],
        child: const MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(
              size: Size(390, 844),
              padding: EdgeInsets.only(top: 59, bottom: 34),
            ),
            child: AppShell(),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(NavigationRail), findsNothing);
    // Verify top notch padding (59px) is NOT added onto bottom NavigationBar (56 + 34 = 90)
    expect(tester.getSize(find.byType(NavigationBar)).height, 90.0);
  });

  testWidgets('InvoiceFormScreen renders all sections without overflow on 360px phone', (
    WidgetTester tester,
  ) async {
    final now = DateTime.now();
    final testUser = UserProfile(
      id: 'test-user-id',
      email: 'fleet@quickbill.app',
      fullName: 'Fleet Manager',
      createdAt: now,
      updatedAt: now,
    );

    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authServiceProvider.overrideWithValue(_FakeAuthService()),
          invoiceDaoProvider.overrideWithValue(_FakeInvoiceDao()),
          authProvider.overrideWith((ref) => _TestAuthNotifier(testUser)),
          vehiclesProvider.overrideWith(_SampleVehiclesNotifier.new),
        ],
        child: const MaterialApp(home: InvoiceFormScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('New Invoice'), findsOneWidget);
    expect(find.text('Invoice & Schedule'), findsOneWidget);
    expect(find.text('# 1'), findsOneWidget);
    expect(find.text('Auto-Assigned'), findsOneWidget);

    final mainScrollable = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(
      find.text('Client & Passenger'),
      250,
      scrollable: mainScrollable,
    );
    expect(find.text('Client & Passenger'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Vehicle & Route'),
      250,
      scrollable: mainScrollable,
    );
    expect(find.text('Vehicle & Route'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Fare & Duty Breakdown'),
      250,
      scrollable: mainScrollable,
    );
    expect(find.text('Fare & Duty Breakdown'), findsOneWidget);

    // Switch Duty Type to Full Day and verify layout stays overflow-free
    await tester.tap(find.text('Full Day'));
    await tester.pumpAndSettle();
    expect(find.text('Total Distance'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Generate & Save Invoice'),
      250,
      scrollable: mainScrollable,
    );
    expect(find.text('Generate & Save Invoice'), findsOneWidget);
  });

  testWidgets('Clicking invoice in AppShell opens InvoiceDetailScreen without duplicate Hero tags', (
    WidgetTester tester,
  ) async {
    final now = DateTime.now();
    final testUser = UserProfile(
      id: 'test-user-id',
      email: 'fleet@quickbill.app',
      fullName: 'Fleet Manager',
      createdAt: now,
      updatedAt: now,
    );

    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authServiceProvider.overrideWithValue(_FakeAuthService()),
          authProvider.overrideWith((ref) => _TestAuthNotifier(testUser)),
          vehiclesProvider.overrideWith(_EmptyVehiclesNotifier.new),
          invoicesProvider.overrideWith(_SampleInvoicesNotifier.new),
          expensesProvider.overrideWith(_EmptyExpensesNotifier.new),
          dashboardSummaryProvider.overrideWith(
            (ref) async => DashboardSummary.empty,
          ),
          syncStatusProvider.overrideWith(
            (ref) async => const SyncStatusOverview(
              pendingCount: 0,
              queueItems: [],
              history: [],
            ),
          ),
          storageInfoProvider.overrideWith(
            (ref) async => const StorageInfo(
              cloudStorageUsedBytes: 0,
              cloudQuotaBytes: 500 * 1024 * 1024,
              pdfCount: 0,
              zipArchiveCount: 0,
              localStorageUsedBytes: 0,
              cloudBackupStatus: 'Synced',
            ),
          ),
        ],
        child: const MaterialApp(home: AppShell()),
      ),
    );
    await tester.pumpAndSettle();

    // Navigate to Invoices tab
    await tester.tap(find.text('Invoices'));
    await tester.pumpAndSettle();

    // Trigger a SnackBar (like after saving an invoice) and verify only 1 SnackBar Hero exists
    ScaffoldMessenger.of(tester.element(find.text('125 • Jasraj Legal')))
        .showSnackBar(const SnackBar(content: Text('Invoice saved')));
    await tester.pump();
    expect(find.text('Invoice saved'), findsOneWidget);

    // Tap the invoice row to open InvoiceDetailScreen while SnackBar is active
    await tester.tap(find.text('125 • Jasraj Legal'));
    await tester.pumpAndSettle();

    expect(find.byType(InvoiceDetailScreen), findsOneWidget);
    expect(find.text('Invoice #125'), findsOneWidget);

    // AppBar has only the Edit action (no Open or Share in AppBar)
    expect(
      find.descendant(
        of: find.byType(AppBar),
        matching: find.byIcon(Icons.edit_rounded),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byType(AppBar),
        matching: find.byIcon(Icons.open_in_new_rounded),
      ),
      findsNothing,
    );
    expect(
      find.descendant(
        of: find.byType(AppBar),
        matching: find.byIcon(Icons.share_rounded),
      ),
      findsNothing,
    );

    // Clear previous SnackBar so it does not cover bottom cards during scrolling/tapping
    ScaffoldMessenger.of(tester.element(find.byType(InvoiceDetailScreen)))
        .clearSnackBars();
    await tester.pumpAndSettle();

    // Scroll to Local PDF Storage and tap Copy Folder Path icon
    final storageFinder = find.text('Local PDF Storage');
    await tester.scrollUntilVisible(
      storageFinder,
      250,
      scrollable: find.byType(Scrollable).last,
    );
    expect(storageFinder, findsOneWidget);
    final copyIconFinder = find.byIcon(Icons.copy_rounded);
    await tester.ensureVisible(copyIconFinder);
    expect(copyIconFinder, findsOneWidget);
    String? copiedToClipboard;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copiedToClipboard = (call.arguments as Map?)?['text'] as String?;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null),
    );

    await tester.tap(copyIconFinder);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(copiedToClipboard, '/tmp/quickbill_pdfs/test-user-id');
    expect(find.textContaining('PDF folder path copied:'), findsOneWidget);

    // Dismiss the copy SnackBar so it does not cover the bottom Delete button
    ScaffoldMessenger.of(tester.element(find.byType(InvoiceDetailScreen)))
        .clearSnackBars();
    await tester.pumpAndSettle();

    // Scroll to Delete Invoice and verify confirmation dialog appears before deleting
    final deleteBtnFinder = find.text('Delete Invoice');
    await tester.scrollUntilVisible(
      deleteBtnFinder,
      250,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.ensureVisible(deleteBtnFinder);
    await tester.tap(deleteBtnFinder);
    await tester.pumpAndSettle();
    expect(find.text('Delete Invoice #125?'), findsOneWidget);
    expect(find.text('Cancel'), findsOneWidget);
    expect(find.text('Delete'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Delete Invoice #125?'), findsNothing);
    expect(find.byType(InvoiceDetailScreen), findsOneWidget);
  });

  testWidgets('sharePositionOrigin returns non-zero Rect within screen bounds', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(402, 874);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    late Rect origin;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: Builder(
              builder: (ctx) {
                return ElevatedButton(
                  onPressed: () {
                    origin = ctx.sharePositionOrigin;
                  },
                  child: const Text('Share'),
                );
              },
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Share'));
    expect(origin.width, greaterThan(0));
    expect(origin.height, greaterThan(0));
    expect(origin.left, greaterThanOrEqualTo(0));
    expect(origin.top, greaterThanOrEqualTo(0));
    expect(origin.right, lessThanOrEqualTo(402));
    expect(origin.bottom, lessThanOrEqualTo(874));
  });

  testWidgets('SyncStatusScreen deletes backup history item on horizontal swipe', (
    WidgetTester tester,
  ) async {
    final now = DateTime.now();
    final testUser = UserProfile(
      id: 'test-user-id',
      email: 'fleet@quickbill.app',
      fullName: 'Fleet Manager',
      createdAt: now,
      updatedAt: now,
    );
    final fakeSyncDao = _FakeSyncDao();
    final records = [
      BackupRecord(
        id: 'log-swipe-1',
        userId: 'test-user-id',
        backupType: 'auto_sync',
        status: 'Partial',
        itemsCount: 0,
        totalBytes: 21197,
        createdAt: now,
      ),
      BackupRecord(
        id: 'log-keep-2',
        userId: 'test-user-id',
        backupType: 'manual',
        status: 'Completed',
        itemsCount: 3,
        totalBytes: 4096,
        createdAt: now.subtract(const Duration(minutes: 5)),
      ),
    ];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authServiceProvider.overrideWithValue(_FakeAuthService()),
          authProvider.overrideWith((ref) => _TestAuthNotifier(testUser)),
          syncDaoProvider.overrideWithValue(fakeSyncDao),
          syncStatusProvider.overrideWith(
            (ref) async => SyncStatusOverview(
              pendingCount: 0,
              queueItems: const [],
              history: records
                  .where((r) => !fakeSyncDao.deletedHistoryIds.contains(r.id))
                  .toList(),
            ),
          ),
        ],
        child: const MaterialApp(home: SyncStatusScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Backup History (2)'), findsOneWidget);
    expect(find.text('auto_sync • Partial'), findsOneWidget);
    expect(find.text('manual • Completed'), findsOneWidget);

    await tester.drag(find.text('auto_sync • Partial'), const Offset(-500, 0));
    await tester.pumpAndSettle();

    expect(fakeSyncDao.deletedHistoryIds, ['log-swipe-1']);
    expect(find.text('Backup History (1)'), findsOneWidget);
    expect(find.text('auto_sync • Partial'), findsNothing);
    expect(find.text('manual • Completed'), findsOneWidget);
  });

  testWidgets('LoginScreen and RegisterScreen render cleanly on 360px phone', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authServiceProvider.overrideWithValue(_FakeAuthService()),
        ],
        child: const MaterialApp(home: LoginScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('QuickBill'), findsOneWidget);
    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.text('Sign In'), findsOneWidget);

    final createAccountFinder = find.text('Create Account');
    await tester.ensureVisible(createAccountFinder);
    await tester.tap(createAccountFinder);
    await tester.pumpAndSettle();

    expect(find.byType(RegisterScreen), findsOneWidget);
    expect(find.text('Join QuickBill'), findsOneWidget);
    expect(find.text('OWNER & AGENCY DETAILS'), findsOneWidget);
    expect(find.text('ACCOUNT CREDENTIALS'), findsOneWidget);
    expect(find.text('Register & Continue'), findsOneWidget);
  });
}
