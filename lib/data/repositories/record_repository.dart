import '../../core/models/piece_record.dart';
import '../../core/models/time_record.dart';
import '../../core/models/work_entry.dart';
import '../../core/utils/app_date.dart';
import '../database/app_database.dart';

class RecordRepository {
  Future<Database> get _db => AppDatabase.instance.database;

  // ---- 写入 ----

  Future<int> insertPiece(PieceRecord r) async {
    final db = await _db;
    return db.insert('piece_records', r.toMap());
  }

  Future<int> updatePiece(PieceRecord r) async {
    final db = await _db;
    return db.update(
      'piece_records',
      r.toMap()..remove('id'),
      where: 'id = ?',
      whereArgs: [r.id],
    );
  }

  Future<int> insertTime(TimeRecord r) async {
    final db = await _db;
    return db.insert('time_records', r.toMap());
  }

  Future<int> updateTime(TimeRecord r) async {
    final db = await _db;
    return db.update(
      'time_records',
      r.toMap()..remove('id'),
      where: 'id = ?',
      whereArgs: [r.id],
    );
  }

  Future<PieceRecord?> getPiece(int id) async {
    final db = await _db;
    final rows =
        await db.query('piece_records', where: 'id = ?', whereArgs: [id]);
    return rows.isEmpty ? null : PieceRecord.fromMap(rows.first);
  }

  /// 指定品类的记录条数与数量合计（用于合并确认）
  Future<({int count, double quantity})> pieceStatsByCategory(
      int categoryId) async {
    final db = await _db;
    final rows = await db.rawQuery('''
      SELECT COUNT(*) AS cnt, COALESCE(SUM(quantity),0) AS qty
      FROM piece_records
      WHERE category_id = ? AND deleted_at IS NULL
    ''', [categoryId]);
    final row = rows.first;
    return (
      count: (row['cnt'] as num?)?.toInt() ?? 0,
      quantity: (row['qty'] as num?)?.toDouble() ?? 0,
    );
  }

  Future<TimeRecord?> getTime(int id) async {
    final db = await _db;
    final rows =
        await db.query('time_records', where: 'id = ?', whereArgs: [id]);
    return rows.isEmpty ? null : TimeRecord.fromMap(rows.first);
  }

  // ---- 汇总查询 ----

  /// 今日合计（分）：piece + time
  Future<int> todayTotalCents({int? companyId}) async {
    final p = await _sumPieceCents(_dayRange(), companyId: companyId);
    final t = await _sumTimeCents(_dayRange(), companyId: companyId);
    return p + t;
  }

  /// 本月合计（分）
  Future<int> monthTotalCents({int? companyId}) async {
    final p = await _sumPieceCents(_monthRange(), companyId: companyId);
    final t = await _sumTimeCents(_monthRange(), companyId: companyId);
    return p + t;
  }

  /// 今日按公司拆分 {companyId: cents}
  Future<Map<int, int>> todayByCompany() async {
    final db = await _db;
    final range = _dayRange();
    final result = <int, int>{};
    for (final table in const ['piece_records', 'time_records']) {
      final amountExpr = table == 'piece_records'
          ? 'ROUND(unit_price_cents * quantity / 100.0)'
          : 'ROUND(hourly_rate_cents * minutes / 60.0)';
      final rows = await db.rawQuery('''
        SELECT company_id, COALESCE(SUM($amountExpr), 0) AS total
        FROM $table
        WHERE deleted_at IS NULL AND work_date >= ? AND work_date < ?
        GROUP BY company_id
      ''', [range.start, range.end]);
      for (final row in rows) {
        final cid = row['company_id'] as int;
        final total = (row['total'] as num).toInt();
        result[cid] = (result[cid] ?? 0) + total;
      }
    }
    return result;
  }

  /// 本月统计：工作天数、总分钟、总金额（分）
  Future<MonthStat> monthStat({int? companyId}) async {
    final db = await _db;
    final range = _monthRange();
    final amountExprTime = 'ROUND(hourly_rate_cents * minutes / 60.0)';
    final pieceRows = await db.rawQuery('''
      SELECT work_date, ROUND(SUM(unit_price_cents * quantity / 100.0)) AS amt
      FROM piece_records
      WHERE deleted_at IS NULL AND work_date >= ? AND work_date < ?
        ${companyId != null ? 'AND company_id = ?' : ''}
      GROUP BY work_date
    ''', [if (companyId != null) companyId, range.start, range.end]
      ..removeWhere((_) => false));
    final timeRows = await db.rawQuery('''
      SELECT work_date, COALESCE(SUM(minutes),0) AS mins,
             ROUND(SUM($amountExprTime)) AS amt
      FROM time_records
      WHERE deleted_at IS NULL AND work_date >= ? AND work_date < ?
        ${companyId != null ? 'AND company_id = ?' : ''}
      GROUP BY work_date
    ''', [if (companyId != null) companyId, range.start, range.end]);

    final days = <int>{};
    int totalMinutes = 0;
    int totalCents = 0;
    for (final r in pieceRows) {
      days.add(r['work_date'] as int);
      totalCents += (r['amt'] as num?)?.toInt() ?? 0;
    }
    for (final r in timeRows) {
      days.add(r['work_date'] as int);
      totalMinutes += (r['mins'] as num?)?.toInt() ?? 0;
      totalCents += (r['amt'] as num?)?.toInt() ?? 0;
    }
    return MonthStat(
      workDays: days.length,
      totalMinutes: totalMinutes,
      totalCents: totalCents,
    );
  }

  // ---- 列表查询 ----

  /// 最近记录（合并计件+计时），按创建时间倒序
  Future<List<WorkEntry>> recent({int limit = 10, int? companyId}) async {
    final db = await _db;
    final cond =
        'deleted_at IS NULL${companyId != null ? ' AND company_id = ?' : ''}';
    final args = companyId != null ? [companyId] : <Object?>[];
    final pieceRows = await db.query('piece_records',
        where: cond, whereArgs: args, orderBy: 'created_at DESC', limit: limit);
    final timeRows = await db.query('time_records',
        where: cond, whereArgs: args, orderBy: 'created_at DESC', limit: limit);
    final entries = <WorkEntry>[
      ...pieceRows.map((e) => WorkEntry.fromPiece(PieceRecord.fromMap(e))),
      ...timeRows.map((e) => WorkEntry.fromTime(TimeRecord.fromMap(e))),
    ];
    entries.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return entries.take(limit).toList();
  }

  /// 历史记录（可筛选公司、月份、类型），按工作日期倒序、创建时间倒序
  Future<List<WorkEntry>> history({
    int? companyId,
    int? workDateStart,
    int? workDateEnd,
    WorkEntryType? type,
    bool includeDeleted = false,
    bool onlyDeleted = false,
    int? limit,
  }) async {
    final db = await _db;
    final buffer = StringBuffer();
    final args = <Object?>[];
    final conds = <String>[];
    if (onlyDeleted) {
      conds.add('deleted_at IS NOT NULL');
    } else if (!includeDeleted) {
      conds.add('deleted_at IS NULL');
    }
    if (companyId != null) {
      conds.add('company_id = ?');
      args.add(companyId);
    }
    if (workDateStart != null) {
      conds.add('work_date >= ?');
      args.add(workDateStart);
    }
    if (workDateEnd != null) {
      conds.add('work_date < ?');
      args.add(workDateEnd);
    }
    if (conds.isNotEmpty) {
      buffer.write('WHERE ${conds.join(' AND ')}');
    }
    final where = buffer.toString();
    final limitSql = limit != null ? ' LIMIT $limit' : '';

    final entries = <WorkEntry>[];
    if (type == null || type == WorkEntryType.piece) {
      final rows = await db.rawQuery(
          'SELECT * FROM piece_records $where ORDER BY work_date DESC, created_at DESC$limitSql',
          args);
      entries.addAll(
          rows.map((e) => WorkEntry.fromPiece(PieceRecord.fromMap(e))));
    }
    if (type == null || type == WorkEntryType.time) {
      final rows = await db.rawQuery(
          'SELECT * FROM time_records $where ORDER BY work_date DESC, created_at DESC$limitSql',
          args);
      entries
          .addAll(rows.map((e) => WorkEntry.fromTime(TimeRecord.fromMap(e))));
    }
    entries.sort((a, b) {
      final d = b.workDate.compareTo(a.workDate);
      if (d != 0) return d;
      return b.createdAt.compareTo(a.createdAt);
    });
    return entries;
  }

  // ---- 软删除 / 回收站 ----

  Future<void> softDeletePiece(int id) => _softDelete('piece_records', id);
  Future<void> softDeleteTime(int id) => _softDelete('time_records', id);

  Future<void> _softDelete(String table, int id) async {
    final db = await _db;
    final now = DateTime.now().millisecondsSinceEpoch;
    await db.update(
      table,
      {'deleted_at': now, 'updated_at': now},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> restorePiece(int id) => _restore('piece_records', id);
  Future<void> restoreTime(int id) => _restore('time_records', id);

  Future<void> _restore(String table, int id) async {
    final db = await _db;
    final now = DateTime.now().millisecondsSinceEpoch;
    await db.update(
      table,
      {'deleted_at': null, 'updated_at': now},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> purgePiece(int id) => _purge('piece_records', id);
  Future<void> purgeTime(int id) => _purge('time_records', id);

  Future<void> _purge(String table, int id) async {
    final db = await _db;
    await db.delete(table, where: 'id = ?', whereArgs: [id]);
  }

  /// 彻底清除超过保留期的已删除记录
  Future<void> purgeExpired({int retentionDays = 30}) async {
    final db = await _db;
    final cutoff = DateTime.now()
        .subtract(Duration(days: retentionDays))
        .millisecondsSinceEpoch;
    for (final t in const ['piece_records', 'time_records']) {
      await db.delete(t, where: 'deleted_at IS NOT NULL AND deleted_at < ?', whereArgs: [cutoff]);
    }
  }

  /// 回收站列表
  Future<List<WorkEntry>> recycleBin() async {
    return history(onlyDeleted: true);
  }

  // ---- 私有辅助 ----

  ({int start, int end}) _dayRange([DateTime? ref]) {
    final d = AppDate.dateOnly(ref ?? DateTime.now());
    final start = d.millisecondsSinceEpoch;
    final end = d.add(const Duration(days: 1)).millisecondsSinceEpoch;
    return (start: start, end: end);
  }

  ({int start, int end}) _monthRange([DateTime? ref]) {
    return (
      start: AppDate.startOfMonthMs(ref),
      end: AppDate.startOfNextMonthMs(ref),
    );
  }

  Future<int> _sumPieceCents(({int start, int end}) range,
      {int? companyId}) async {
    final db = await _db;
    final cond = StringBuffer('deleted_at IS NULL AND work_date >= ? AND work_date < ?');
    final args = <Object?>[range.start, range.end];
    if (companyId != null) {
      cond.write(' AND company_id = ?');
      args.add(companyId);
    }
    final rows = await db.rawQuery(
        'SELECT COALESCE(SUM(ROUND(unit_price_cents * quantity / 100.0)),0) AS s FROM piece_records WHERE $cond',
        args);
    return (rows.first['s'] as num?)?.toInt() ?? 0;
  }

  Future<int> _sumTimeCents(({int start, int end}) range,
      {int? companyId}) async {
    final db = await _db;
    final cond = StringBuffer('deleted_at IS NULL AND work_date >= ? AND work_date < ?');
    final args = <Object?>[range.start, range.end];
    if (companyId != null) {
      cond.write(' AND company_id = ?');
      args.add(companyId);
    }
    final rows = await db.rawQuery(
        'SELECT COALESCE(SUM(ROUND(hourly_rate_cents * minutes / 60.0)),0) AS s FROM time_records WHERE $cond',
        args);
    return (rows.first['s'] as num?)?.toInt() ?? 0;
  }
}

class MonthStat {
  final int workDays;
  final int totalMinutes;
  final int totalCents;
  const MonthStat({
    required this.workDays,
    required this.totalMinutes,
    required this.totalCents,
  });
  double get totalHours => totalMinutes / 60.0;
}
