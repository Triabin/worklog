import 'piece_record.dart';
import 'time_record.dart';

enum WorkEntryType { piece, time }

/// 统一展示用的记录项，聚合计件 / 计时两种记录，方便列表与最近记录渲染。
class WorkEntry {
  final WorkEntryType type;
  final int id;
  final int companyId;
  final int workDate;
  final String title;
  final String subtitle;
  final int amountCents;
  final int createdAt;
  final int? deletedAt;
  final int? minutes; // 计时条目
  final double? quantity; // 计件条目

  const WorkEntry({
    required this.type,
    required this.id,
    required this.companyId,
    required this.workDate,
    required this.title,
    required this.subtitle,
    required this.amountCents,
    required this.createdAt,
    this.deletedAt,
    this.minutes,
    this.quantity,
  });

  factory WorkEntry.fromPiece(PieceRecord r) => WorkEntry(
        type: WorkEntryType.piece,
        id: r.id!,
        companyId: r.companyId,
        workDate: r.workDate,
        title: r.categoryNameSnapshot,
        subtitle: '计件 ×${_fmtQty(r.quantity)} · ¥${r.amountYuan}',
        amountCents: r.amountCents,
        createdAt: r.createdAt,
        deletedAt: r.deletedAt,
        quantity: r.quantity,
      );

  factory WorkEntry.fromTime(TimeRecord r) => WorkEntry(
        type: WorkEntryType.time,
        id: r.id!,
        companyId: r.companyId,
        workDate: r.workDate,
        title: '计时',
        subtitle: '${r.hoursText} 小时 · ¥${r.amountYuan}',
        amountCents: r.amountCents,
        createdAt: r.createdAt,
        deletedAt: r.deletedAt,
        minutes: r.minutes,
      );

  static String _fmtQty(double q) {
    if (q == q.roundToDouble()) return q.toInt().toString();
    return q.toString();
  }
}
