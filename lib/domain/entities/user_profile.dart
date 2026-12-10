class UserProfile {
  final String id;
  final String email;
  final String fullName;
  final String? companyName;
  final String? companyAddress;
  final String? phone;
  final int cloudQuotaBytes;
  final bool autoRetentionEnabled;
  final DateTime createdAt;
  final DateTime updatedAt;

  const UserProfile({
    required this.id,
    required this.email,
    required this.fullName,
    this.companyName,
    this.companyAddress,
    this.phone,
    this.cloudQuotaBytes = 500 * 1024 * 1024,
    this.autoRetentionEnabled = false,
    required this.createdAt,
    required this.updatedAt,
  });

  UserProfile copyWith({
    String? id,
    String? email,
    String? fullName,
    String? companyName,
    String? companyAddress,
    String? phone,
    int? cloudQuotaBytes,
    bool? autoRetentionEnabled,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return UserProfile(
      id: id ?? this.id,
      email: email ?? this.email,
      fullName: fullName ?? this.fullName,
      companyName: companyName ?? this.companyName,
      companyAddress: companyAddress ?? this.companyAddress,
      phone: phone ?? this.phone,
      cloudQuotaBytes: cloudQuotaBytes ?? this.cloudQuotaBytes,
      autoRetentionEnabled: autoRetentionEnabled ?? this.autoRetentionEnabled,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'email': email,
        'full_name': fullName,
        'company_name': companyName,
        'company_address': companyAddress,
        'phone': phone,
        'cloud_quota_bytes': cloudQuotaBytes,
        'auto_retention_enabled': autoRetentionEnabled ? 1 : 0,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt.toIso8601String(),
      };

  factory UserProfile.fromMap(Map<String, dynamic> map) => UserProfile(
        id: map['id'] as String,
        email: (map['email'] as String?) ?? '',
        fullName: (map['full_name'] as String?) ?? 'Fleet Owner',
        companyName: map['company_name'] as String?,
        companyAddress: map['company_address'] as String?,
        phone: map['phone'] as String?,
        cloudQuotaBytes: (map['cloud_quota_bytes'] as int?) ?? (500 * 1024 * 1024),
        autoRetentionEnabled: (map['auto_retention_enabled'] ?? 0) == 1 ||
            map['auto_retention_enabled'] == true,
        createdAt: DateTime.parse(map['created_at'] as String),
        updatedAt: DateTime.parse(map['updated_at'] as String),
      );
}
