/// 计件品类，归属公司
class Category {
  final int? id;
  final int companyId;
  final String name;
  final String? imagePath; // 相对 app 文档目录的路径，如 category_images/xxx.jpg
  final int unitPriceUnits; // 单价（万分之一元/件，支持 4 位小数）
  final int createdAt;
  final int updatedAt;
  final int? deletedAt;

  const Category({
    this.id,
    required this.companyId,
    required this.name,
    this.imagePath,
    this.unitPriceUnits = 0,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  Category copyWith({
    int? id,
    int? companyId,
    String? name,
    String? imagePath,
    int? unitPriceUnits,
    int? createdAt,
    int? updatedAt,
    int? deletedAt,
  }) {
    return Category(
      id: id ?? this.id,
      companyId: companyId ?? this.companyId,
      name: name ?? this.name,
      imagePath: imagePath ?? this.imagePath,
      unitPriceUnits: unitPriceUnits ?? this.unitPriceUnits,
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
        // 列名为历史遗留，v2 起存放「万分之一元」
        'unit_price_cents': unitPriceUnits,
        'created_at': createdAt,
        'updated_at': updatedAt,
        'deleted_at': deletedAt,
      };

  factory Category.fromMap(Map<String, Object?> map) => Category(
        id: map['id'] as int?,
        companyId: map['company_id'] as int,
        name: map['name'] as String,
        imagePath: map['image_path'] as String?,
        unitPriceUnits: (map['unit_price_cents'] as int?) ?? 0,
        createdAt: map['created_at'] as int,
        updatedAt: map['updated_at'] as int,
        deletedAt: map['deleted_at'] as int?,
      );
}
