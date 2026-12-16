import '../../core/models/company.dart';
import '../database/app_database.dart';

class CompanyRepository {
  Future<Database> get _db => AppDatabase.instance.database;

  Future<List<Company>> all({bool includeDeleted = false}) async {
    final db = await _db;
    final where = includeDeleted ? null : 'deleted_at IS NULL';
    final rows = await db.query(
      'companies',
      where: where,
      orderBy: 'updated_at DESC',
    );
    return rows.map(Company.fromMap).toList();
  }

  Future<Company?> getById(int id) async {
    final db = await _db;
    final rows = await db.query(
      'companies',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return Company.fromMap(rows.first);
  }

  Future<int> insert(Company company) async {
    final db = await _db;
    return db.insert('companies', company.toMap());
  }

  Future<int> update(Company company) async {
    final db = await _db;
    return db.update(
      'companies',
      company.toMap()..remove('id'),
      where: 'id = ?',
      whereArgs: [company.id],
    );
  }

  /// 软删除公司及其品类；记录一并标记删除。
  Future<void> softDelete(int id) async {
    final db = await _db;
    final now = DateTime.now().millisecondsSinceEpoch;
    await db.update(
      'companies',
      {'deleted_at': now, 'updated_at': now},
      where: 'id = ?',
      whereArgs: [id],
    );
    await db.update(
      'categories',
      {'deleted_at': now, 'updated_at': now},
      where: 'company_id = ? AND deleted_at IS NULL',
      whereArgs: [id],
    );
    await db.update(
      'piece_records',
      {'deleted_at': now, 'updated_at': now},
      where: 'company_id = ? AND deleted_at IS NULL',
      whereArgs: [id],
    );
    await db.update(
      'time_records',
      {'deleted_at': now, 'updated_at': now},
      where: 'company_id = ? AND deleted_at IS NULL',
      whereArgs: [id],
    );
  }
}
