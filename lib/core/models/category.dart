/// 计件品类，归属公司
class Category {
  final int? id;
  final int companyId;
  final String name;
  final String? imagePath; // 相对 app 文档目录的路径，如 category_images/xxx.jpg
  final int unitPriceCents; // 单价（分/件）
  final int createdAt;
  final int updatedAt;
  final int? deletedAt;

  const Category({
    this.id,
    required this.companyId,
    required this.name,
    this.imagePath,
    this.unitPriceCents = 0,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  Category copyWith({
    int? id,
    int? companyId,
    String? name,
    String? imagePath,
    int? unitPriceCents,
    int? createdAt,
    int? updatedAt,
    int? deletedAt,
  }) {
    return Category(
      id: id ?? this.id,
      companyId: companyId ?? this.companyId,
      name: name ?? this.name,
      imagePath: imagePath ?? this.imagePath,
      unitPriceCents: unitPriceCents ?? this.unitPriceCents,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
    );
  }

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'company_id': companyId,
        'name': name,
        'image_path': imagePath,
        'unit_price_cents': unitPriceCents,
        'created_at': createdAt,
        'updated_at': updatedAt,
        'deleted_at': deletedAt,
      };

  factory Category.fromMap(Map<String, Object?> map) => Category(
        id: map['id'] as int?,
        companyId: map['company_id'] as int,
        name: map['name'] as String,
        imagePath: map['image_path'] as String?,
        unitPriceCents: (map['unit_price_cents'] as int?) ?? 0,
        createdAt: map['created_at'] as int,
        updatedAt: map['updated_at'] as int,
        deletedAt: map['deleted_at'] as int?,
      );
}
