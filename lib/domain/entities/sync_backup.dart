import 'vehicle.dart';

class SyncQueueItem {
  final String id;
  final String userId;
  final String entityType; // 'invoice', 'vehicle', 'expense', 'pdf'
  final String entityId;
  final String operation; // 'upsert', 'delete', 'upload_pdf'
  final String payloadJson;
  final SyncState status;
  final int retryCount;
  final String? lastError;
  final DateTime createdAt;
  final DateTime updatedAt;

  const SyncQueueItem({
    required this.id,
    required this.userId,
    required this.entityType,
    required this.entityId,
    required this.operation,
    required this.payloadJson,
    this.status = SyncState.pending,
    this.retryCount = 0,
    this.lastError,
    required this.createdAt,
    required this.updatedAt,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'user_id': userId,
        'entity_type': entityType,
        'entity_id': entityId,
        'operation': operation,
        'payload_json': payloadJson,
        'status': status.label,
        'retry_count': retryCount,
        'last_error': lastError,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt.toIso8601String(),
      };

  factory SyncQueueItem.fromMap(Map<String, dynamic> map) => SyncQueueItem(
        id: map['id'] as String,
        userId: map['user_id'] as String,
        entityType: map['entity_type'] as String,
        entityId: map['entity_id'] as String,
        operation: map['operation'] as String,
        payloadJson: map['payload_json'] as String,
        status: SyncState.fromString(map['status'] as String?),
        retryCount: (map['retry_count'] as int?) ?? 0,
        lastError: map['last_error'] as String?,
        createdAt: DateTime.parse(map['created_at'] as String),
        updatedAt: DateTime.parse(map['updated_at'] as String),
      );
}

class BackupRecord {
  final String id;
  final String userId;
  final String backupType;
  final String status;
  final int itemsCount;
  final int totalBytes;
  final String? notes;
  final DateTime createdAt;
  final DateTime? completedAt;

  const BackupRecord({
    required this.id,
    required this.userId,
    required this.backupType,
    required this.status,
    this.itemsCount = 0,
    this.totalBytes = 0,
    this.notes,
    required this.createdAt,
    this.completedAt,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'user_id': userId,
        'backup_type': backupType,
        'status': status,
        'items_count': itemsCount,
        'total_bytes': totalBytes,
        'notes': notes,
        'created_at': createdAt.toIso8601String(),
        'completed_at': completedAt?.toIso8601String(),
      };

  factory BackupRecord.fromMap(Map<String, dynamic> map) => BackupRecord(
        id: map['id'] as String,
        userId: map['user_id'] as String,
        backupType: map['backup_type'] as String,
        status: map['status'] as String,
        itemsCount: (map['items_count'] as int?) ?? 0,
        totalBytes: (map['total_bytes'] as int?) ?? 0,
        notes: map['notes'] as String?,
        createdAt: DateTime.parse(map['created_at'] as String),
        completedAt: map['completed_at'] != null
            ? DateTime.tryParse(map['completed_at'] as String)
            : null,
      );
}
