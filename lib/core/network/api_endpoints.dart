class ApiEndpoints {
  ApiEndpoints._();

  static const String authMe = '/api/auth/me';

  static const String invoices = '/api/invoices';
  static String invoiceById(String id) => '/api/invoices/$id';

  static const String vehicles = '/api/vehicles';
  static String vehicleById(String id) => '/api/vehicles/$id';

  static const String expenses = '/api/expenses';
  static String expenseById(String id) => '/api/expenses/$id';

  static const String syncPush = '/api/sync/push';
  static const String syncPull = '/api/sync/pull';
  static const String syncStatus = '/api/sync/status';

  static const String backupSync = '/api/backup/sync';
  static const String backupStatus = '/api/backup/status';
  static const String backupHistory = '/api/backup/history';

  static const String restoreStart = '/api/restore/start';
  static const String restoreStatus = '/api/restore/status';

  static const String storageUsage = '/api/storage/usage';
  static const String storageArchives = '/api/storage/archives';
  static const String storageArchive = '/api/storage/archive';
  static const String storageCleanup = '/api/storage/cleanup';
  static String storageUploadPdf(String invoiceId) => '/api/storage/upload/$invoiceId';
  static String storageDownloadPdf(String invoiceId) => '/api/storage/download/$invoiceId';
  static String storageDownloadArchive(String archiveId) => '/api/storage/archives/$archiveId/download';
}
