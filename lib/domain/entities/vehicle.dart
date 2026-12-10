enum SyncState {
  pending('Pending'),
  syncing('Syncing'),
  synced('Synced'),
  failed('Failed');

  final String label;
  const SyncState(this.label);

  static SyncState fromString(String? value) {
    switch (value?.toLowerCase()) {
      case 'syncing':
        return SyncState.syncing;
      case 'synced':
        return SyncState.synced;
      case 'failed':
        return SyncState.failed;
      default:
        return SyncState.pending;
    }
  }
}

class Vehicle {
  final String id;
  final String userId;
  final String vehicleNumber;
  final String vehicleName;
  final String vehicleType;
  final String model;
  final DateTime? registrationDate;
  final String? insuranceDetails;
  final String status;
  final SyncState syncStatus;
  final bool isDeleted;
  final DateTime createdAt;
  final DateTime updatedAt;

  const Vehicle({
    required this.id,
    required this.userId,
    required this.vehicleNumber,
    required this.vehicleName,
    required this.vehicleType,
    required this.model,
    this.registrationDate,
    this.insuranceDetails,
    this.status = 'Active',
    this.syncStatus = SyncState.pending,
    this.isDeleted = false,
    required this.createdAt,
    required this.updatedAt,
  });

  Vehicle copyWith({
    String? id,
    String? userId,
    String? vehicleNumber,
    String? vehicleName,
    String? vehicleType,
    String? model,
    DateTime? registrationDate,
    String? insuranceDetails,
    String? status,
    SyncState? syncStatus,
    bool? isDeleted,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Vehicle(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      vehicleNumber: vehicleNumber ?? this.vehicleNumber,
      vehicleName: vehicleName ?? this.vehicleName,
      vehicleType: vehicleType ?? this.vehicleType,
      model: model ?? this.model,
      registrationDate: registrationDate ?? this.registrationDate,
      insuranceDetails: insuranceDetails ?? this.insuranceDetails,
      status: status ?? this.status,
      syncStatus: syncStatus ?? this.syncStatus,
      isDeleted: isDeleted ?? this.isDeleted,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'user_id': userId,
        'vehicle_number': vehicleNumber,
        'vehicle_name': vehicleName,
        'vehicle_type': vehicleType,
        'model': model,
        'registration_date': registrationDate?.toIso8601String(),
        'insurance_details': insuranceDetails,
        'status': status,
        'sync_status': syncStatus.label,
        'is_deleted': isDeleted ? 1 : 0,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt.toIso8601String(),
      };

  Map<String, dynamic> toApiJson() => {
        'id': id,
        'vehicle_number': vehicleNumber,
        'vehicle_name': vehicleName,
        'vehicle_type': vehicleType,
        'model': model,
        'registration_date': registrationDate?.toIso8601String(),
        'insurance_details': insuranceDetails,
        'status': status,
        'is_deleted': isDeleted,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt.toIso8601String(),
      };

  factory Vehicle.fromMap(Map<String, dynamic> map) => Vehicle(
        id: map['id'] as String,
        userId: map['user_id'] as String? ?? '',
        vehicleNumber: map['vehicle_number'] as String,
        vehicleName: map['vehicle_name'] as String,
        vehicleType: map['vehicle_type'] as String,
        model: (map['model'] as String?) ?? '',
        registrationDate: map['registration_date'] != null
            ? DateTime.tryParse(map['registration_date'] as String)
            : null,
        insuranceDetails: map['insurance_details'] as String?,
        status: (map['status'] as String?) ?? 'Active',
        syncStatus: SyncState.fromString(map['sync_status'] as String?),
        isDeleted: (map['is_deleted'] ?? 0) == 1 || map['is_deleted'] == true,
        createdAt: DateTime.parse(map['created_at'] as String),
        updatedAt: DateTime.parse(map['updated_at'] as String),
      );
}
