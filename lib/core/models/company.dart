/// 公司
class Company {
  final int? id;
  final String name;
  final String? address;
  final String? phone;
  final int defaultHourlyRateCents; // 工时单价默认值（分/小时）
  final int createdAt; // ms
  final int updatedAt; // ms
  final int? deletedAt; // ms, 软删除

  const Company({
    this.id,
    required this.name,
    this.address,
    this.phone,
    this.defaultHourlyRateCents = 0,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  Company copyWith({
    int? id,
    String? name,
    String? address,
    String? phone,
    int? defaultHourlyRateCents,
    int? createdAt,
    int? updatedAt,
    int? deletedAt,
  }) {
    return Company(
      id: id ?? this.id,
      name: name ?? this.name,
      address: address ?? this.address,
      phone: phone ?? this.phone,
      defaultHourlyRateCents:
          defaultHourlyRateCents ?? this.defaultHourlyRateCents,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
    );
  }

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'name': name,
        'address': address,
        'phone': phone,
        'default_hourly_rate_cents': defaultHourlyRateCents,
        'created_at': createdAt,
        'updated_at': updatedAt,
        'deleted_at': deletedAt,
      };

  factory Company.fromMap(Map<String, Object?> map) => Company(
        id: map['id'] as int?,
        name: map['name'] as String,
        address: map['address'] as String?,
        phone: map['phone'] as String?,
        defaultHourlyRateCents:
            (map['default_hourly_rate_cents'] as int?) ?? 0,
        createdAt: map['created_at'] as int,
        updatedAt: map['updated_at'] as int,
        deletedAt: map['deleted_at'] as int?,
      );
}
