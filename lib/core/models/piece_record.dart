import '../utils/money.dart';

/// 计件记录
class PieceRecord {
  final int? id;
  final int companyId;
  final int categoryId;
  final String categoryNameSnapshot; // 录入时的品类名快照
  final double quantity; // 数量（可小数）
  final int unitPriceCents; // 录入时单价快照（分）
  final int workDate; // 工作日期 ms（当天 00:00）
  final String? remark;
  final int createdAt;
  final int updatedAt;
  final int? deletedAt;

  const PieceRecord({
    this.id,
    required this.companyId,
    required this.categoryId,
    required this.categoryNameSnapshot,
    required this.quantity,
    required this.unitPriceCents,
    required this.workDate,
    this.remark,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  /// 金额（分）：单价 × 数量，四舍五入
  int get amountCents => (unitPriceCents * quantity).round();

  String get amountYuan => Money.format(amountCents);

  PieceRecord copyWith({
    int? id,
    int? companyId,
    int? categoryId,
    String? categoryNameSnapshot,
    double? quantity,
    int? unitPriceCents,
    int? workDate,
    String? remark,
    int? createdAt,
    int? updatedAt,
    int? deletedAt,
  }) {
    return PieceRecord(
      id: id ?? this.id,
      companyId: companyId ?? this.companyId,
      categoryId: categoryId ?? this.categoryId,
      categoryNameSnapshot:
          categoryNameSnapshot ?? this.categoryNameSnapshot,
      quantity: quantity ?? this.quantity,
      unitPriceCents: unitPriceCents ?? this.unitPriceCents,
      workDate: workDate ?? this.workDate,
      remark: remark ?? this.remark,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
    );
  }

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'company_id': companyId,
        'category_id': categoryId,
        'category_name_snapshot': categoryNameSnapshot,
        'quantity': quantity,
        'unit_price_cents': unitPriceCents,
        'work_date': workDate,
        'remark': remark,
        'created_at': createdAt,
        'updated_at': updatedAt,
        'deleted_at': deletedAt,
      };

  factory PieceRecord.fromMap(Map<String, Object?> map) => PieceRecord(
        id: map['id'] as int?,
        companyId: map['company_id'] as int,
        categoryId: map['category_id'] as int,
        categoryNameSnapshot:
            (map['category_name_snapshot'] as String?) ?? '',
        quantity: (map['quantity'] as num).toDouble(),
        unitPriceCents: (map['unit_price_cents'] as int?) ?? 0,
        workDate: map['work_date'] as int,
        remark: map['remark'] as String?,
        createdAt: map['created_at'] as int,
        updatedAt: map['updated_at'] as int,
        deletedAt: map['deleted_at'] as int?,
      );
}
