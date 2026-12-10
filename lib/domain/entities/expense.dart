import 'vehicle.dart';

class Expense {
  final String id;
  final String userId;
  final String? vehicleId;
  final String? vehicleNumber;
  final String category;
  final double amount;
  final DateTime expenseDate;
  final String description;
  final String? notes;
  final SyncState syncStatus;
  final bool isDeleted;
  final DateTime createdAt;
  final DateTime updatedAt;

  const Expense({
    required this.id,
    required this.userId,
    this.vehicleId,
    this.vehicleNumber,
    required this.category,
    required this.amount,
    required this.expenseDate,
    required this.description,
    this.notes,
    this.syncStatus = SyncState.pending,
    this.isDeleted = false,
    required this.createdAt,
    required this.updatedAt,
  });

  Expense copyWith({
    String? id,
    String? userId,
    String? vehicleId,
    String? vehicleNumber,
    String? category,
    double? amount,
    DateTime? expenseDate,
    String? description,
    String? notes,
    SyncState? syncStatus,
    bool? isDeleted,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Expense(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      vehicleId: vehicleId ?? this.vehicleId,
      vehicleNumber: vehicleNumber ?? this.vehicleNumber,
      category: category ?? this.category,
      amount: amount ?? this.amount,
      expenseDate: expenseDate ?? this.expenseDate,
      description: description ?? this.description,
      notes: notes ?? this.notes,
      syncStatus: syncStatus ?? this.syncStatus,
      isDeleted: isDeleted ?? this.isDeleted,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'user_id': userId,
        'vehicle_id': vehicleId,
        'vehicle_number': vehicleNumber,
        'category': category,
        'amount': amount,
        'expense_date': expenseDate.toIso8601String(),
        'description': description,
        'notes': notes,
        'sync_status': syncStatus.label,
        'is_deleted': isDeleted ? 1 : 0,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt.toIso8601String(),
      };

  Map<String, dynamic> toApiJson() => {
        'id': id,
        'vehicle_id': vehicleId,
        'vehicle_number': vehicleNumber,
        'category': category,
        'amount': amount,
        'expense_date': expenseDate.toIso8601String(),
        'description': description,
        'notes': notes,
        'is_deleted': isDeleted,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt.toIso8601String(),
      };

  factory Expense.fromMap(Map<String, dynamic> map) => Expense(
        id: map['id'] as String,
        userId: map['user_id'] as String? ?? '',
        vehicleId: map['vehicle_id'] as String?,
        vehicleNumber: map['vehicle_number'] as String?,
        category: map['category'] as String,
        amount: (map['amount'] as num).toDouble(),
        expenseDate: DateTime.parse(map['expense_date'] as String),
        description: (map['description'] as String?) ?? '',
        notes: map['notes'] as String?,
        syncStatus: SyncState.fromString(map['sync_status'] as String?),
        isDeleted: (map['is_deleted'] ?? 0) == 1 || map['is_deleted'] == true,
        createdAt: DateTime.parse(map['created_at'] as String),
        updatedAt: DateTime.parse(map['updated_at'] as String),
      );
}
