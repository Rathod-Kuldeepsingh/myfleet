class Driver {
  final String id;
  final String userId;
  final String name;
  final String phone;
  final String? licenseNumber;
  final String? vehicleId;
  final String status;
  final DateTime createdAt;
  final DateTime updatedAt;

  const Driver({
    required this.id,
    required this.userId,
    required this.name,
    required this.phone,
    this.licenseNumber,
    this.vehicleId,
    this.status = 'Active',
    required this.createdAt,
    required this.updatedAt,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'user_id': userId,
        'name': name,
        'phone': phone,
        'license_number': licenseNumber,
        'vehicle_id': vehicleId,
        'status': status,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt.toIso8601String(),
      };

  factory Driver.fromMap(Map<String, dynamic> map) => Driver(
        id: map['id'] as String,
        userId: map['user_id'] as String? ?? '',
        name: map['name'] as String,
        phone: (map['phone'] as String?) ?? '',
        licenseNumber: map['license_number'] as String?,
        vehicleId: map['vehicle_id'] as String?,
        status: (map['status'] as String?) ?? 'Active',
        createdAt: DateTime.parse(map['created_at'] as String),
        updatedAt: DateTime.parse(map['updated_at'] as String),
      );
}

class Payment {
  final String id;
  final String userId;
  final String invoiceId;
  final double amount;
  final DateTime paymentDate;
  final String paymentMethod;
  final String? referenceNumber;
  final String? notes;
  final DateTime createdAt;
  final DateTime updatedAt;

  const Payment({
    required this.id,
    required this.userId,
    required this.invoiceId,
    required this.amount,
    required this.paymentDate,
    required this.paymentMethod,
    this.referenceNumber,
    this.notes,
    required this.createdAt,
    required this.updatedAt,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'user_id': userId,
        'invoice_id': invoiceId,
        'amount': amount,
        'payment_date': paymentDate.toIso8601String(),
        'payment_method': paymentMethod,
        'reference_number': referenceNumber,
        'notes': notes,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt.toIso8601String(),
      };

  factory Payment.fromMap(Map<String, dynamic> map) => Payment(
        id: map['id'] as String,
        userId: map['user_id'] as String? ?? '',
        invoiceId: map['invoice_id'] as String,
        amount: (map['amount'] as num).toDouble(),
        paymentDate: DateTime.parse(map['payment_date'] as String),
        paymentMethod: (map['payment_method'] as String?) ?? 'Cash',
        referenceNumber: map['reference_number'] as String?,
        notes: map['notes'] as String?,
        createdAt: DateTime.parse(map['created_at'] as String),
        updatedAt: DateTime.parse(map['updated_at'] as String),
      );
}
