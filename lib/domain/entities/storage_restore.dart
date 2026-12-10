enum StorageWarningLevel {
  normal('Healthy'),
  warning('Storage Warning (70%+)'),
  recommendBackup('Backup Recommended (85%+)'),
  critical('Critical Storage Alert (95%+)');

  final String label;
  const StorageWarningLevel(this.label);
}

class ArchiveMetadata {
  final String id;
  final String archiveName;
  final String monthKey;
  final int pdfCount;
  final int sizeBytes;
  final String? cloudPath;
  final String? localPath;
  final bool originalsCleaned;
  final bool verified;
  final DateTime createdAt;

  const ArchiveMetadata({
    required this.id,
    required this.archiveName,
    required this.monthKey,
    required this.pdfCount,
    required this.sizeBytes,
    this.cloudPath,
    this.localPath,
    this.originalsCleaned = false,
    this.verified = true,
    required this.createdAt,
  });

  factory ArchiveMetadata.fromJson(Map<String, dynamic> json) => ArchiveMetadata(
        id: json['id'] as String,
        archiveName: json['archive_name'] as String,
        monthKey: json['month_key'] as String,
        pdfCount: (json['pdf_count'] as int?) ?? 0,
        sizeBytes: (json['size_bytes'] as int?) ?? 0,
        cloudPath: json['cloud_path'] as String?,
        localPath: json['local_path'] as String?,
        originalsCleaned: (json['originals_cleaned'] as bool?) ?? false,
        verified: (json['verified'] as bool?) ?? true,
        createdAt: DateTime.parse(json['created_at'] as String),
      );
}

class StorageInfo {
  final int cloudStorageUsedBytes;
  final int cloudQuotaBytes;
  final int pdfCount;
  final int zipArchiveCount;
  final int localStorageUsedBytes;
  final String cloudBackupStatus;
  final List<ArchiveMetadata> archives;

  const StorageInfo({
    required this.cloudStorageUsedBytes,
    required this.cloudQuotaBytes,
    required this.pdfCount,
    required this.zipArchiveCount,
    required this.localStorageUsedBytes,
    required this.cloudBackupStatus,
    this.archives = const [],
  });

  int get availableBytes =>
      cloudQuotaBytes > cloudStorageUsedBytes ? cloudQuotaBytes - cloudStorageUsedBytes : 0;

  double get usageRatio =>
      cloudQuotaBytes > 0 ? (cloudStorageUsedBytes / cloudQuotaBytes).clamp(0.0, 1.5) : 0.0;

  double get usagePercentage => usageRatio * 100.0;

  StorageWarningLevel get warningLevel {
    if (usageRatio >= 0.95) return StorageWarningLevel.critical;
    if (usageRatio >= 0.85) return StorageWarningLevel.recommendBackup;
    if (usageRatio >= 0.70) return StorageWarningLevel.warning;
    return StorageWarningLevel.normal;
  }
}

class RestoreProgress {
  final String stage;
  final int totalItems;
  final int processedItems;
  final int restoredVehicles;
  final int restoredInvoices;
  final int restoredExpenses;
  final int restoredPdfs;
  final String message;
  final bool isRunning;
  final bool isComplete;
  final String? error;

  const RestoreProgress({
    this.stage = 'Idle',
    this.totalItems = 0,
    this.processedItems = 0,
    this.restoredVehicles = 0,
    this.restoredInvoices = 0,
    this.restoredExpenses = 0,
    this.restoredPdfs = 0,
    this.message = 'Ready to restore cloud data to this device.',
    this.isRunning = false,
    this.isComplete = false,
    this.error,
  });

  double get fraction => totalItems > 0 ? (processedItems / totalItems).clamp(0.0, 1.0) : 0.0;

  RestoreProgress copyWith({
    String? stage,
    int? totalItems,
    int? processedItems,
    int? restoredVehicles,
    int? restoredInvoices,
    int? restoredExpenses,
    int? restoredPdfs,
    String? message,
    bool? isRunning,
    bool? isComplete,
    String? error,
  }) {
    return RestoreProgress(
      stage: stage ?? this.stage,
      totalItems: totalItems ?? this.totalItems,
      processedItems: processedItems ?? this.processedItems,
      restoredVehicles: restoredVehicles ?? this.restoredVehicles,
      restoredInvoices: restoredInvoices ?? this.restoredInvoices,
      restoredExpenses: restoredExpenses ?? this.restoredExpenses,
      restoredPdfs: restoredPdfs ?? this.restoredPdfs,
      message: message ?? this.message,
      isRunning: isRunning ?? this.isRunning,
      isComplete: isComplete ?? this.isComplete,
      error: error,
    );
  }
}
