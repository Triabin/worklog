import '../utils/app_date.dart';
import '../utils/money.dart';

/// 计时记录
class TimeRecord {
  final int? id;
  final int companyId;
  final int minutes; // 工时（分钟）
  final int hourlyRateCents; // 录入时工时单价快照（分/小时）
  final int workDate; // 工作日期 ms（当天 00:00）
  final String? remark;
  final int createdAt;
  final int updatedAt;
  final int? deletedAt;

  const TimeRecord({
    this.id,
    required this.companyId,
    required this.minutes,
    required this.hourlyRateCents,
    required this.workDate,
    this.remark,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  double get hours => minutes / 60.0;

  String get hoursText => AppDate.formatHours(minutes);

  /// 金额（分）：单价 × 分钟 / 60，四舍五入
  int get amountCents => (hourlyRateCents * minutes / 60).round();

  String get amountYuan => Money.format(amountCents);

  TimeRecord copyWith({
    int? id,
    int? companyId,
    int? minutes,
    int? hourlyRateCents,
    int? workDate,
    String? remark,
    int? createdAt,
    int? updatedAt,
    int? deletedAt,
  }) {
    return TimeRecord(
      id: id ?? this.id,
      companyId: companyId ?? this.companyId,
      minutes: minutes ?? this.minutes,
      hourlyRateCents: hourlyRateCents ?? this.hourlyRateCents,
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
        'minutes': minutes,
        'hourly_rate_cents': hourlyRateCents,
        'work_date': workDate,
        'remark': remark,
        'created_at': createdAt,
        'updated_at': updatedAt,
        'deleted_at': deletedAt,
      };

  factory TimeRecord.fromMap(Map<String, Object?> map) => TimeRecord(
        id: map['id'] as int?,
        companyId: map['company_id'] as int,
        minutes: (map['minutes'] as int?) ?? 0,
        hourlyRateCents: (map['hourly_rate_cents'] as int?) ?? 0,
        workDate: map['work_date'] as int,
        remark: map['remark'] as String?,
        createdAt: map['created_at'] as int,
        updatedAt: map['updated_at'] as int,
        deletedAt: map['deleted_at'] as int?,
      );
}
