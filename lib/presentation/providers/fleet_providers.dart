import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/app_constants.dart';
import '../../core/utils/date_filter.dart';
import '../../domain/entities/dashboard_summary.dart';
import '../../domain/entities/expense.dart';
import '../../domain/entities/invoice.dart';
import '../../domain/entities/storage_restore.dart';
import '../../domain/entities/sync_backup.dart';
import '../../domain/entities/vehicle.dart';
import '../../services/sync_service.dart';
import 'app_providers.dart';
import 'auth_provider.dart';

final themeModeProvider = StateProvider<ThemeMode>((ref) => ThemeMode.system);

final dashboardFilterProvider = StateProvider<DateRangeFilter>(
  (ref) => DateRangeFilter.fromPreset(DashboardFilterPreset.thisMonth),
);

final dashboardSummaryProvider = FutureProvider<DashboardSummary>((ref) async {
  final user = ref.watch(authProvider).user;
  if (user == null) return DashboardSummary.empty;
  final filter = ref.watch(dashboardFilterProvider);
  // Watch mutations so dashboard recalculates whenever local data changes
  ref.watch(vehiclesProvider);
  ref.watch(invoicesProvider);
  ref.watch(expensesProvider);
  return ref.read(dashboardDaoProvider).getSummary(user.id, filter);
});

// ================= VEHICLES =================
class VehiclesNotifier extends AsyncNotifier<List<Vehicle>> {
  @override
  Future<List<Vehicle>> build() async {
    final user = ref.watch(authProvider).user;
    if (user == null) return [];
    return ref.read(vehicleDaoProvider).getVehicles(user.id);
  }

  Future<void> saveVehicle(Vehicle vehicle) async {
    await ref.read(vehicleDaoProvider).upsertVehicleWithSync(vehicle);
    ref.invalidateSelf();
    unawaited(_triggerSync(vehicle.userId));
  }

  Future<void> deleteVehicle(String userId, String vehicleId) async {
    await ref.read(vehicleDaoProvider).deleteVehicleWithSync(userId, vehicleId);
    ref.invalidateSelf();
    ref.invalidate(syncStatusProvider);
    unawaited(_triggerSync(userId));
  }

  Future<void> _triggerSync(String userId) async {
    await ref.read(syncServiceProvider).processQueue(userId);
    ref.invalidateSelf();
    ref.invalidate(syncStatusProvider);
  }
}

final vehiclesProvider = AsyncNotifierProvider<VehiclesNotifier, List<Vehicle>>(
  VehiclesNotifier.new,
);

// ================= INVOICES =================
class InvoiceFilterState {
  final String searchQuery;
  final String paymentStatus;
  final String? vehicleId;

  const InvoiceFilterState({
    this.searchQuery = '',
    this.paymentStatus = 'All',
    this.vehicleId,
  });

  InvoiceFilterState copyWith({
    String? searchQuery,
    String? paymentStatus,
    String? vehicleId,
    bool clearVehicle = false,
  }) {
    return InvoiceFilterState(
      searchQuery: searchQuery ?? this.searchQuery,
      paymentStatus: paymentStatus ?? this.paymentStatus,
      vehicleId: clearVehicle ? null : (vehicleId ?? this.vehicleId),
    );
  }
}

final invoiceFilterProvider = StateProvider<InvoiceFilterState>(
  (ref) => const InvoiceFilterState(),
);

class InvoicesNotifier extends AsyncNotifier<List<Invoice>> {
  @override
  Future<List<Invoice>> build() async {
    final user = ref.watch(authProvider).user;
    if (user == null) return [];
    final filter = ref.watch(invoiceFilterProvider);
    return ref.read(invoiceDaoProvider).getInvoices(
          user.id,
          searchQuery: filter.searchQuery,
          paymentStatus: filter.paymentStatus,
          vehicleId: filter.vehicleId,
        );
  }

  Future<Invoice> saveInvoiceAndGeneratePdf(Invoice invoice) async {
    final owner = ref.read(authProvider).user;
    final pdfInfo = await ref.read(pdfServiceProvider).saveInvoicePdf(
          invoice,
          owner: owner,
        );
    final updated = invoice.copyWith(
      pdfPath: pdfInfo.path,
      pdfSizeBytes: pdfInfo.sizeBytes,
      syncStatus: SyncState.pending,
      updatedAt: DateTime.now().toUtc(),
    );
    await ref.read(invoiceDaoProvider).upsertInvoiceWithSync(
          updated,
          enqueuePdfUpload: true,
        );
    ref.invalidateSelf();
    // Non-blocking background sync
    unawaited(_triggerSync(updated.userId));
    return updated;
  }

  Future<void> deleteInvoice(String userId, String invoiceId) async {
    final pdfPath = await ref
        .read(invoiceDaoProvider)
        .deleteInvoiceWithSync(userId, invoiceId);
    await ref.read(pdfServiceProvider).deleteInvoicePdfFile(
          userId,
          invoiceId,
          explicitPath: pdfPath,
        );
    ref.invalidateSelf();
    ref.invalidate(storageInfoProvider);
    ref.invalidate(syncStatusProvider);
    unawaited(_triggerSync(userId));
  }

  Future<void> _triggerSync(String userId) async {
    await ref.read(syncServiceProvider).processQueue(userId);
    ref.invalidateSelf();
    ref.invalidate(syncStatusProvider);
  }
}

final invoicesProvider = AsyncNotifierProvider<InvoicesNotifier, List<Invoice>>(
  InvoicesNotifier.new,
);

// ================= EXPENSES =================
class ExpenseFilterState {
  final String? vehicleId;
  final String category;
  final DateTime? startDate;
  final DateTime? endDate;

  const ExpenseFilterState({
    this.vehicleId,
    this.category = 'All',
    this.startDate,
    this.endDate,
  });

  bool get hasDateRange => startDate != null && endDate != null;

  ExpenseFilterState copyWith({
    String? vehicleId,
    bool clearVehicle = false,
    String? category,
    DateTime? startDate,
    DateTime? endDate,
    bool clearDateRange = false,
  }) {
    return ExpenseFilterState(
      vehicleId: clearVehicle ? null : (vehicleId ?? this.vehicleId),
      category: category ?? this.category,
      startDate: clearDateRange ? null : (startDate ?? this.startDate),
      endDate: clearDateRange ? null : (endDate ?? this.endDate),
    );
  }
}

final expenseFilterProvider = StateProvider<ExpenseFilterState>(
  (ref) => const ExpenseFilterState(),
);

class ExpensesNotifier extends AsyncNotifier<List<Expense>> {
  @override
  Future<List<Expense>> build() async {
    final user = ref.watch(authProvider).user;
    if (user == null) return [];
    final filter = ref.watch(expenseFilterProvider);
    DateTime? start;
    DateTime? end;
    if (filter.startDate != null && filter.endDate != null) {
      start = DateTime(
        filter.startDate!.year,
        filter.startDate!.month,
        filter.startDate!.day,
      );
      end = DateTime(
        filter.endDate!.year,
        filter.endDate!.month,
        filter.endDate!.day,
        23,
        59,
        59,
        999,
      );
    }
    return ref.read(expenseDaoProvider).getExpenses(
          user.id,
          vehicleId: filter.vehicleId,
          category: filter.category,
          startDate: start,
          endDate: end,
        );
  }

  Future<void> saveExpense(Expense expense) async {
    await ref.read(expenseDaoProvider).upsertExpenseWithSync(expense);
    ref.invalidateSelf();
    unawaited(_triggerSync(expense.userId));
  }

  Future<void> deleteExpense(String userId, String expenseId) async {
    await ref.read(expenseDaoProvider).deleteExpenseWithSync(userId, expenseId);
    ref.invalidateSelf();
    ref.invalidate(syncStatusProvider);
    unawaited(_triggerSync(userId));
  }

  Future<void> _triggerSync(String userId) async {
    await ref.read(syncServiceProvider).processQueue(userId);
    ref.invalidateSelf();
    ref.invalidate(syncStatusProvider);
  }
}

final expensesProvider = AsyncNotifierProvider<ExpensesNotifier, List<Expense>>(
  ExpensesNotifier.new,
);

// ================= SYNC & STORAGE & RESTORE =================
class SyncStatusOverview {
  final int pendingCount;
  final List<SyncQueueItem> queueItems;
  final List<BackupRecord> history;

  const SyncStatusOverview({
    required this.pendingCount,
    required this.queueItems,
    required this.history,
  });
}

final syncStatusProvider = FutureProvider<SyncStatusOverview>((ref) async {
  final user = ref.watch(authProvider).user;
  if (user == null) {
    return const SyncStatusOverview(pendingCount: 0, queueItems: [], history: []);
  }
  final syncDao = ref.watch(syncDaoProvider);
  final pending = await syncDao.getPendingCount(user.id);
  final items = await syncDao.getAllQueueItems(user.id);
  final history = await syncDao.getBackupHistory(user.id);
  return SyncStatusOverview(
    pendingCount: pending,
    queueItems: items,
    history: history,
  );
});

final manualSyncControllerProvider =
    StateNotifierProvider<ManualSyncController, AsyncValue<SyncResult?>>((ref) {
  return ManualSyncController(ref);
});

class ManualSyncController extends StateNotifier<AsyncValue<SyncResult?>> {
  final Ref _ref;
  ManualSyncController(this._ref) : super(const AsyncValue.data(null));

  Future<SyncResult?> syncNow() async {
    final user = _ref.read(authProvider).user;
    if (user == null) return null;
    state = const AsyncValue.loading();
    try {
      final result = await _ref.read(syncServiceProvider).processQueue(user.id);
      state = AsyncValue.data(result);
      _ref.invalidate(syncStatusProvider);
      _ref.invalidate(vehiclesProvider);
      _ref.invalidate(invoicesProvider);
      _ref.invalidate(expensesProvider);
      return result;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      return null;
    }
  }

  Future<SyncResult?> reuploadLocalPdfs() async {
    final user = _ref.read(authProvider).user;
    if (user == null) return null;
    final count = await _ref.read(invoiceDaoProvider).requeueAllLocalPdfs(user.id);
    if (count == 0) {
      return const SyncResult(
        processed: 0,
        succeeded: 0,
        failed: 0,
        message: 'No local PDF files found to upload.',
      );
    }
    return syncNow();
  }
}

final storageInfoProvider = FutureProvider<StorageInfo>((ref) async {
  final user = ref.watch(authProvider).user;
  if (user == null) {
    return const StorageInfo(
      cloudStorageUsedBytes: 0,
      cloudQuotaBytes: AppConstants.defaultCloudQuotaBytes,
      pdfCount: 0,
      zipArchiveCount: 0,
      localStorageUsedBytes: 0,
      cloudBackupStatus: 'Offline',
    );
  }

  final localBytes = await ref.read(pdfServiceProvider).calculateLocalStorageUsed(user.id);
  final invoices = await ref.read(invoiceDaoProvider).getInvoices(user.id);
  final localPdfCount = invoices.where((i) => i.pdfPath != null && i.pdfPath!.isNotEmpty).length;
  final pending = await ref.read(syncDaoProvider).getPendingCount(user.id);

  try {
    final remote = await ref.read(apiServiceProvider).getStorageUsage(
          configuredQuotaBytes: user.cloudQuotaBytes,
        );
    return StorageInfo(
      cloudStorageUsedBytes: remote.cloudStorageUsedBytes,
      cloudQuotaBytes: user.cloudQuotaBytes,
      pdfCount: remote.pdfCount > 0 ? remote.pdfCount : localPdfCount,
      zipArchiveCount: remote.zipArchiveCount,
      localStorageUsedBytes: localBytes,
      cloudBackupStatus: pending > 0 ? '$pending pending sync' : remote.cloudBackupStatus,
      archives: remote.archives,
    );
  } catch (_) {
    return StorageInfo(
      cloudStorageUsedBytes: 0,
      cloudQuotaBytes: user.cloudQuotaBytes,
      pdfCount: localPdfCount,
      zipArchiveCount: 0,
      localStorageUsedBytes: localBytes,
      cloudBackupStatus: pending > 0 ? 'Offline ($pending queued)' : 'Local Only / Offline',
    );
  }
});

class RestoreController extends StateNotifier<RestoreProgress> {
  final Ref _ref;
  RestoreController(this._ref) : super(const RestoreProgress());

  Future<void> startRestore({
    String? monthKey,
    String? vehicleId,
    bool overwriteConflicts = false,
  }) async {
    final user = _ref.read(authProvider).user;
    if (user == null) return;
    await for (final progress in _ref.read(restoreServiceProvider).restoreFromCloud(
          userId: user.id,
          monthKey: monthKey,
          vehicleId: vehicleId,
          overwriteConflicts: overwriteConflicts,
        )) {
      state = progress;
    }
    _ref.invalidate(vehiclesProvider);
    _ref.invalidate(invoicesProvider);
    _ref.invalidate(expensesProvider);
    _ref.invalidate(dashboardSummaryProvider);
  }
}

final restoreControllerProvider =
    StateNotifierProvider<RestoreController, RestoreProgress>((ref) {
  return RestoreController(ref);
});
