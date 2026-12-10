import 'dart:io';
import 'package:dio/dio.dart';
import '../../core/network/api_client.dart';
import '../../core/network/api_endpoints.dart';
import '../../domain/entities/storage_restore.dart';

class QuickBillApiService {
  final ApiClient _client;

  QuickBillApiService(this._client);

  Future<Map<String, dynamic>> getMe() async {
    final res = await _client.get<Map<String, dynamic>>(ApiEndpoints.authMe);
    return res.data ?? {};
  }

  Future<void> deleteInvoice(String invoiceId) async {
    await _client.delete<Map<String, dynamic>>(ApiEndpoints.invoiceById(invoiceId));
  }

  Future<void> deleteVehicle(String vehicleId) async {
    await _client.delete<Map<String, dynamic>>(ApiEndpoints.vehicleById(vehicleId));
  }

  Future<void> deleteExpense(String expenseId) async {
    await _client.delete<Map<String, dynamic>>(ApiEndpoints.expenseById(expenseId));
  }

  Future<Map<String, dynamic>> pushSync({
    required List<Map<String, dynamic>> vehicles,
    required List<Map<String, dynamic>> invoices,
    required List<Map<String, dynamic>> expenses,
  }) async {
    final res = await _client.post<Map<String, dynamic>>(
      ApiEndpoints.syncPush,
      data: {
        'vehicles': vehicles,
        'invoices': invoices,
        'expenses': expenses,
      },
    );
    return res.data ?? {};
  }

  Future<Map<String, dynamic>> pullSync({
    String? since,
    String? monthKey,
    String? vehicleId,
  }) async {
    final res = await _client.get<Map<String, dynamic>>(
      ApiEndpoints.syncPull,
      queryParameters: {
        'since': ?since,
        'month_key': ?monthKey,
        'vehicle_id': ?vehicleId,
      },
    );
    return res.data ?? {};
  }

  Future<Map<String, dynamic>> getSyncStatus() async {
    final res = await _client.get<Map<String, dynamic>>(ApiEndpoints.syncStatus);
    return res.data ?? {};
  }

  Future<Map<String, dynamic>> uploadInvoicePdf({
    required String invoiceId,
    required File pdfFile,
  }) async {
    final formData = FormData.fromMap({
      'file': await MultipartFile.fromFile(
        pdfFile.path,
        filename: 'invoice_$invoiceId.pdf',
      ),
    });
    final res = await _client.post<Map<String, dynamic>>(
      ApiEndpoints.storageUploadPdf(invoiceId),
      data: formData,
    );
    return res.data ?? {};
  }

  Future<void> downloadInvoicePdf({
    required String invoiceId,
    required String savePath,
  }) async {
    await _client.rawDio.download(
      ApiEndpoints.storageDownloadPdf(invoiceId),
      savePath,
    );
  }

  Future<void> downloadArchiveZip({
    required String archiveId,
    required String savePath,
  }) async {
    await _client.rawDio.download(
      ApiEndpoints.storageDownloadArchive(archiveId),
      savePath,
    );
  }

  Future<Map<String, dynamic>> triggerBackupSync() async {
    final res = await _client.post<Map<String, dynamic>>(ApiEndpoints.backupSync);
    return res.data ?? {};
  }

  Future<StorageInfo> getStorageUsage({required int configuredQuotaBytes}) async {
    final res = await _client.get<Map<String, dynamic>>(
      ApiEndpoints.storageUsage,
      queryParameters: {'quota_bytes': configuredQuotaBytes},
    );
    final data = res.data ?? {};
    final archivesRaw = (data['archives'] as List?) ?? [];
    return StorageInfo(
      cloudStorageUsedBytes: (data['cloud_storage_used_bytes'] as int?) ?? 0,
      cloudQuotaBytes: (data['cloud_quota_bytes'] as int?) ?? configuredQuotaBytes,
      pdfCount: (data['pdf_count'] as int?) ?? 0,
      zipArchiveCount: (data['zip_archive_count'] as int?) ?? archivesRaw.length,
      localStorageUsedBytes: (data['local_storage_used_bytes'] as int?) ?? 0,
      cloudBackupStatus: (data['cloud_backup_status'] as String?) ?? 'Synced',
      archives: archivesRaw
          .map((e) => ArchiveMetadata.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
    );
  }

  Future<Map<String, dynamic>> createStorageArchive({
    int olderThanDays = 30,
    bool deleteOriginalsAfterVerify = false,
  }) async {
    final res = await _client.post<Map<String, dynamic>>(
      ApiEndpoints.storageArchive,
      data: {
        'older_than_days': olderThanDays,
        'delete_originals_after_verify': deleteOriginalsAfterVerify,
      },
    );
    return res.data ?? {};
  }

  Future<Map<String, dynamic>> cleanupArchivedOriginals({
    required String archiveId,
    required bool confirmedByUser,
  }) async {
    final res = await _client.post<Map<String, dynamic>>(
      ApiEndpoints.storageCleanup,
      data: {
        'archive_id': archiveId,
        'confirmed': confirmedByUser,
      },
    );
    return res.data ?? {};
  }

  Future<Map<String, dynamic>> startRestore({
    String? monthKey,
    String? vehicleId,
  }) async {
    final res = await _client.post<Map<String, dynamic>>(
      ApiEndpoints.restoreStart,
      data: {
        'month_key': ?monthKey,
        'vehicle_id': ?vehicleId,
      },
    );
    return res.data ?? {};
  }
}
