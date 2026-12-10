import 'vehicle.dart';

class Invoice {
  final String id;
  final String userId;
  final String invoiceNumber;
  final DateTime invoiceDate;
  final String customerName;
  final String customerAddress;
  final String? bookedBy;
  final String? guestName;
  final String? vehicleId;
  final String vehicleNumber;
  final String vehicleType;
  final String dutyType; // 'Local' | 'Full Day' | 'Intercity'
  final String tripDescription;
  final DateTime startDateTime;
  final DateTime endDateTime;
  final double startingKm;
  final double closingKm;
  final double totalKm;
  final double perKmRate;
  final double perHourRate;
  final double localBaseFare;
  final double dailyAllowance;
  final double officeWithdrawal;
  final double extraKm;
  final double extraHours;
  final double extraHourRate;
  final double tollAndTax;
  final double additionalCharges;
  final double totalAmount;
  final String paymentStatus;
  final String paymentMethod;
  final String? pdfPath;
  final int pdfSizeBytes;
  final String? cloudPdfPath;
  final SyncState syncStatus;
  final bool isDeleted;
  final DateTime createdAt;
  final DateTime updatedAt;

  const Invoice({
    required this.id,
    required this.userId,
    required this.invoiceNumber,
    required this.invoiceDate,
    required this.customerName,
    required this.customerAddress,
    this.bookedBy,
    this.guestName,
    this.vehicleId,
    required this.vehicleNumber,
    required this.vehicleType,
    this.dutyType = 'Local',
    this.tripDescription = '',
    required this.startDateTime,
    required this.endDateTime,
    this.startingKm = 0,
    this.closingKm = 0,
    required this.totalKm,
    required this.perKmRate,
    this.perHourRate = 0,
    this.localBaseFare = 0,
    this.dailyAllowance = 0,
    this.officeWithdrawal = 0,
    this.extraKm = 0,
    this.extraHours = 0,
    this.extraHourRate = 0,
    this.tollAndTax = 0,
    this.additionalCharges = 0,
    required this.totalAmount,
    this.paymentStatus = 'Pending',
    this.paymentMethod = 'Cash',
    this.pdfPath,
    this.pdfSizeBytes = 0,
    this.cloudPdfPath,
    this.syncStatus = SyncState.pending,
    this.isDeleted = false,
    required this.createdAt,
    required this.updatedAt,
  });

  static double calculateTotal({
    String dutyType = 'Intercity',
    double localBaseFare = 0,
    required double totalKm,
    required double perKmRate,
    double perHourRate = 0,
    double hours = 0,
    double extraKm = 0,
    double extraHours = 0,
    double extraHourRate = 0,
    double dailyAllowance = 0,
    double tollAndTax = 0,
    double additionalCharges = 0,
    double officeWithdrawal = 0,
  }) {
    final double gross;
    if (dutyType == 'Local') {
      // Local duty: Local Base + (Extra KM * Extra KM Rate/perKmRate) + (Extra Hours * Extra Hr Rate) + DA + Toll + Additional
      final extraKmCharge = extraKm * perKmRate;
      final extraHrCharge = extraHours * extraHourRate;
      gross = localBaseFare +
          extraKmCharge +
          extraHrCharge +
          dailyAllowance +
          tollAndTax +
          additionalCharges;
    } else {
      // Full Day / Intercity: (Total KM * Rate/KM) + (Extra KM * Rate/KM) + (hours * perHourRate) + DA + Toll + Additional
      final kmFare = (totalKm + extraKm) * perKmRate;
      final hourFare = hours * perHourRate;
      gross = kmFare +
          hourFare +
          dailyAllowance +
          tollAndTax +
          additionalCharges;
    }
    final net = gross - officeWithdrawal;
    return net > 0 ? net : 0;
  }

  Invoice copyWith({
    String? id,
    String? userId,
    String? invoiceNumber,
    DateTime? invoiceDate,
    String? customerName,
    String? customerAddress,
    String? bookedBy,
    String? guestName,
    String? vehicleId,
    String? vehicleNumber,
    String? vehicleType,
    String? dutyType,
    String? tripDescription,
    DateTime? startDateTime,
    DateTime? endDateTime,
    double? startingKm,
    double? closingKm,
    double? totalKm,
    double? perKmRate,
    double? perHourRate,
    double? localBaseFare,
    double? dailyAllowance,
    double? officeWithdrawal,
    double? extraKm,
    double? extraHours,
    double? extraHourRate,
    double? tollAndTax,
    double? additionalCharges,
    double? totalAmount,
    String? paymentStatus,
    String? paymentMethod,
    String? pdfPath,
    int? pdfSizeBytes,
    String? cloudPdfPath,
    SyncState? syncStatus,
    bool? isDeleted,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Invoice(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      invoiceNumber: invoiceNumber ?? this.invoiceNumber,
      invoiceDate: invoiceDate ?? this.invoiceDate,
      customerName: customerName ?? this.customerName,
      customerAddress: customerAddress ?? this.customerAddress,
      bookedBy: bookedBy ?? this.bookedBy,
      guestName: guestName ?? this.guestName,
      vehicleId: vehicleId ?? this.vehicleId,
      vehicleNumber: vehicleNumber ?? this.vehicleNumber,
      vehicleType: vehicleType ?? this.vehicleType,
      dutyType: dutyType ?? this.dutyType,
      tripDescription: tripDescription ?? this.tripDescription,
      startDateTime: startDateTime ?? this.startDateTime,
      endDateTime: endDateTime ?? this.endDateTime,
      startingKm: startingKm ?? this.startingKm,
      closingKm: closingKm ?? this.closingKm,
      totalKm: totalKm ?? this.totalKm,
      perKmRate: perKmRate ?? this.perKmRate,
      perHourRate: perHourRate ?? this.perHourRate,
      localBaseFare: localBaseFare ?? this.localBaseFare,
      dailyAllowance: dailyAllowance ?? this.dailyAllowance,
      officeWithdrawal: officeWithdrawal ?? this.officeWithdrawal,
      extraKm: extraKm ?? this.extraKm,
      extraHours: extraHours ?? this.extraHours,
      extraHourRate: extraHourRate ?? this.extraHourRate,
      tollAndTax: tollAndTax ?? this.tollAndTax,
      additionalCharges: additionalCharges ?? this.additionalCharges,
      totalAmount: totalAmount ?? this.totalAmount,
      paymentStatus: paymentStatus ?? this.paymentStatus,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      pdfPath: pdfPath ?? this.pdfPath,
      pdfSizeBytes: pdfSizeBytes ?? this.pdfSizeBytes,
      cloudPdfPath: cloudPdfPath ?? this.cloudPdfPath,
      syncStatus: syncStatus ?? this.syncStatus,
      isDeleted: isDeleted ?? this.isDeleted,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'user_id': userId,
        'invoice_number': invoiceNumber,
        'invoice_date': invoiceDate.toIso8601String(),
        'customer_name': customerName,
        'customer_address': customerAddress,
        'booked_by': bookedBy,
        'guest_name': guestName,
        'vehicle_id': vehicleId,
        'vehicle_number': vehicleNumber,
        'vehicle_type': vehicleType,
        'duty_type': dutyType,
        'trip_description': tripDescription,
        'start_datetime': startDateTime.toIso8601String(),
        'end_datetime': endDateTime.toIso8601String(),
        'starting_km': startingKm,
        'closing_km': closingKm,
        'total_km': totalKm,
        'per_km_rate': perKmRate,
        'per_hour_rate': perHourRate,
        'local_base_fare': localBaseFare,
        'daily_allowance': dailyAllowance,
        'office_withdrawal': officeWithdrawal,
        'extra_km': extraKm,
        'extra_hours': extraHours,
        'extra_hour_rate': extraHourRate,
        'toll_and_tax': tollAndTax,
        'additional_charges': additionalCharges,
        'total_amount': totalAmount,
        'payment_status': paymentStatus,
        'payment_method': paymentMethod,
        'pdf_path': pdfPath,
        'pdf_size_bytes': pdfSizeBytes,
        'cloud_pdf_path': cloudPdfPath,
        'sync_status': syncStatus.label,
        'is_deleted': isDeleted ? 1 : 0,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt.toIso8601String(),
      };

  Map<String, dynamic> toApiJson() => {
        'id': id,
        'invoice_number': invoiceNumber,
        'invoice_date': invoiceDate.toIso8601String(),
        'customer_name': customerName,
        'customer_address': customerAddress,
        'booked_by': bookedBy,
        'guest_name': guestName,
        'vehicle_id': vehicleId,
        'vehicle_number': vehicleNumber,
        'vehicle_type': vehicleType,
        'duty_type': dutyType,
        'trip_description': tripDescription,
        'start_datetime': startDateTime.toIso8601String(),
        'end_datetime': endDateTime.toIso8601String(),
        'starting_km': startingKm,
        'closing_km': closingKm,
        'total_km': totalKm,
        'per_km_rate': perKmRate,
        'per_hour_rate': perHourRate,
        'local_base_fare': localBaseFare,
        'daily_allowance': dailyAllowance,
        'office_withdrawal': officeWithdrawal,
        'extra_km': extraKm,
        'extra_hours': extraHours,
        'extra_hour_rate': extraHourRate,
        'toll_and_tax': tollAndTax,
        'additional_charges': additionalCharges,
        'total_amount': totalAmount,
        'payment_status': paymentStatus,
        'payment_method': paymentMethod,
        'pdf_size_bytes': pdfSizeBytes,
        'cloud_pdf_path': cloudPdfPath,
        'is_deleted': isDeleted,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt.toIso8601String(),
      };

  factory Invoice.fromMap(Map<String, dynamic> map) => Invoice(
        id: map['id'] as String,
        userId: map['user_id'] as String? ?? '',
        invoiceNumber: map['invoice_number'] as String,
        invoiceDate: DateTime.parse(map['invoice_date'] as String),
        customerName: map['customer_name'] as String,
        customerAddress: (map['customer_address'] as String?) ?? '',
        bookedBy: map['booked_by'] as String?,
        guestName: map['guest_name'] as String?,
        vehicleId: map['vehicle_id'] as String?,
        vehicleNumber: map['vehicle_number'] as String,
        vehicleType: (map['vehicle_type'] as String?) ?? 'Sedan',
        dutyType: (map['duty_type'] as String?) ?? 'Local',
        tripDescription: (map['trip_description'] as String?) ?? '',
        startDateTime: DateTime.parse(map['start_datetime'] as String),
        endDateTime: DateTime.parse(map['end_datetime'] as String),
        startingKm: (map['starting_km'] as num? ?? 0).toDouble(),
        closingKm: (map['closing_km'] as num? ?? 0).toDouble(),
        totalKm: (map['total_km'] as num).toDouble(),
        perKmRate: (map['per_km_rate'] as num).toDouble(),
        perHourRate: (map['per_hour_rate'] as num? ?? 0).toDouble(),
        localBaseFare: (map['local_base_fare'] as num? ?? 0).toDouble(),
        dailyAllowance: (map['daily_allowance'] as num? ?? 0).toDouble(),
        officeWithdrawal: (map['office_withdrawal'] as num? ?? 0).toDouble(),
        extraKm: (map['extra_km'] as num? ?? 0).toDouble(),
        extraHours: (map['extra_hours'] as num? ?? 0).toDouble(),
        extraHourRate: (map['extra_hour_rate'] as num? ?? 0).toDouble(),
        tollAndTax: (map['toll_and_tax'] as num? ?? 0).toDouble(),
        additionalCharges: (map['additional_charges'] as num? ?? 0).toDouble(),
        totalAmount: (map['total_amount'] as num).toDouble(),
        paymentStatus: (map['payment_status'] as String?) ?? 'Pending',
        paymentMethod: (map['payment_method'] as String?) ?? 'Cash',
        pdfPath: map['pdf_path'] as String?,
        pdfSizeBytes: (map['pdf_size_bytes'] as int?) ?? 0,
        cloudPdfPath: map['cloud_pdf_path'] as String?,
        syncStatus: SyncState.fromString(map['sync_status'] as String?),
        isDeleted: (map['is_deleted'] ?? 0) == 1 || map['is_deleted'] == true,
        createdAt: DateTime.parse(map['created_at'] as String),
        updatedAt: DateTime.parse(map['updated_at'] as String),
      );
}
