import '../../core/models/category.dart';
import '../database/app_database.dart';

class CategoryRepository {
  Future<Database> get _db => AppDatabase.instance.database;

  Future<List<Category>> byCompany(int companyId,
      {bool includeDeleted = false}) async {
    final db = await _db;
    final where = StringBuffer('company_id = ?');
    final args = <Object?>[companyId];
    if (!includeDeleted) {
      where.write(' AND deleted_at IS NULL');
    }
    final rows = await db.query(
      'categories',
      where: where.toString(),
      whereArgs: args,
      orderBy: 'updated_at DESC',
    );
    return rows.map(Category.fromMap).toList();
  }

  Future<Category?> getById(int id) async {
    final db = await _db;
    final rows = await db.query(
      'categories',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return Category.fromMap(rows.first);
  }

  /// 同公司内按名称查找（忽略大小写与首尾空格）
  Future<Category?> findByName(int companyId, String name) async {
    final db = await _db;
    final rows = await db.query(
      'categories',
      where:
          'company_id = ? AND deleted_at IS NULL AND LOWER(TRIM(name)) = ?',
      whereArgs: [companyId, name.trim().toLowerCase()],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return Category.fromMap(rows.first);
  }

  Future<int> insert(Category category) async {
    final db = await _db;
    return db.insert('categories', category.toMap());
  }

  Future<int> update(Category category) async {
    final db = await _db;
    return db.update(
      'categories',
      category.toMap()..remove('id'),
      where: 'id = ?',
      whereArgs: [category.id],
    );
  }

  /// 合并品类：把 fromId 的记录迁移到 toId（保留记录单价快照，仅改 category_id），
  /// 然后软删除 fromId。合并前应由上层做名称冲突确认。
  Future<void> merge({required int fromId, required int toId}) async {
    final db = await _db;
    final now = DateTime.now().millisecondsSinceEpoch;
    await db.update(
      'piece_records',
      {'category_id': toId, 'updated_at': now},
      where: 'category_id = ? AND deleted_at IS NULL',
      whereArgs: [fromId],
    );
    await db.update(
      'categories',
      {'deleted_at': now, 'updated_at': now},
      where: 'id = ?',
      whereArgs: [fromId],
    );
  }

  Future<void> softDelete(int id) async {
    final db = await _db;
    final now = DateTime.now().millisecondsSinceEpoch;
    await db.update(
      'categories',
      {'deleted_at': now, 'updated_at': now},
      where: 'id = ?',
      whereArgs: [id],
    );
  }
}
