import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/network/api_client.dart';
import '../../data/local/daos/dashboard_dao.dart';
import '../../data/local/daos/driver_payment_dao.dart';
import '../../data/local/daos/expense_dao.dart';
import '../../data/local/daos/invoice_dao.dart';
import '../../data/local/daos/sync_dao.dart';
import '../../data/local/daos/user_dao.dart';
import '../../data/local/daos/vehicle_dao.dart';
import '../../data/local/database_helper.dart';
import '../../data/remote/quickbill_api_service.dart';
import '../../data/remote/supabase_auth_service.dart';
import '../../services/pdf_service.dart';
import '../../services/restore_service.dart';
import '../../services/sync_service.dart';

final databaseHelperProvider = Provider<DatabaseHelper>((ref) {
  return DatabaseHelper();
});

final userDaoProvider = Provider<UserDao>((ref) {
  return UserDao(ref.watch(databaseHelperProvider));
});

final vehicleDaoProvider = Provider<VehicleDao>((ref) {
  return VehicleDao(ref.watch(databaseHelperProvider));
});

final invoiceDaoProvider = Provider<InvoiceDao>((ref) {
  return InvoiceDao(ref.watch(databaseHelperProvider));
});

final expenseDaoProvider = Provider<ExpenseDao>((ref) {
  return ExpenseDao(ref.watch(databaseHelperProvider));
});

final syncDaoProvider = Provider<SyncDao>((ref) {
  return SyncDao(ref.watch(databaseHelperProvider));
});

final driverPaymentDaoProvider = Provider<DriverPaymentDao>((ref) {
  return DriverPaymentDao(ref.watch(databaseHelperProvider));
});

final dashboardDaoProvider = Provider<DashboardDao>((ref) {
  return DashboardDao(ref.watch(databaseHelperProvider));
});

final authServiceProvider = Provider<SupabaseAuthService>((ref) {
  return SupabaseAuthService(ref.watch(userDaoProvider));
});

final apiClientProvider = Provider<ApiClient>((ref) {
  final authService = ref.watch(authServiceProvider);
  return ApiClient(tokenProvider: authService.getAccessToken);
});

final apiServiceProvider = Provider<QuickBillApiService>((ref) {
  return QuickBillApiService(ref.watch(apiClientProvider));
});

final pdfServiceProvider = Provider<PdfService>((ref) {
  return PdfService();
});

final syncServiceProvider = Provider<SyncService>((ref) {
  final authService = ref.watch(authServiceProvider);
  final service = SyncService(
    syncDao: ref.watch(syncDaoProvider),
    vehicleDao: ref.watch(vehicleDaoProvider),
    invoiceDao: ref.watch(invoiceDaoProvider),
    expenseDao: ref.watch(expenseDaoProvider),
    apiService: ref.watch(apiServiceProvider),
    tokenProvider: authService.getAccessToken,
    pdfService: ref.watch(pdfServiceProvider),
    userDao: ref.watch(userDaoProvider),
  );
  ref.onDispose(service.dispose);
  return service;
});

final restoreServiceProvider = Provider<RestoreService>((ref) {
  return RestoreService(
    apiService: ref.watch(apiServiceProvider),
    vehicleDao: ref.watch(vehicleDaoProvider),
    invoiceDao: ref.watch(invoiceDaoProvider),
    expenseDao: ref.watch(expenseDaoProvider),
    pdfService: ref.watch(pdfServiceProvider),
  );
});
