import 'dart:async';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

export 'package:sqflite/sqflite.dart' show Database;

import '../../core/constants.dart';

/// SQLite 数据库封装：单例 + 可关闭重开（WebDAV 恢复时需替换数据库文件）。
class AppDatabase {
  AppDatabase._();
  static final AppDatabase instance = AppDatabase._();

  Database? _db;
  String? _dbPath;

  String get dbPath => _dbPath!;

  Future<Database> get database async {
    if (_db != null) return _db!;
    _db = await _open();
    return _db!;
  }

  Future<String> _resolvePath() async {
    final dir = await getApplicationDocumentsDirectory();
    return p.join(dir.path, AppConstants.dbFileName);
  }

  Future<Database> _open() async {
    final path = await _resolvePath();
    _dbPath = path;
    return openDatabase(
      path,
      version: AppConstants.dbVersion,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    const batchStatements = [
      '''
      CREATE TABLE companies (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        address TEXT,
        phone TEXT,
        default_hourly_rate_cents INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        deleted_at INTEGER
      );
      ''',
      '''
      CREATE TABLE categories (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        company_id INTEGER NOT NULL,
        name TEXT NOT NULL,
        image_path TEXT,
        unit_price_cents INTEGER NOT NULL DEFAULT 0, -- 列名为历史遗留，v2 起存放「万分之一元」
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        deleted_at INTEGER
      );
      ''',
      '''
      CREATE TABLE piece_records (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        company_id INTEGER NOT NULL,
        category_id INTEGER NOT NULL,
        category_name_snapshot TEXT NOT NULL,
        quantity REAL NOT NULL,
        unit_price_cents INTEGER NOT NULL, -- 列名为历史遗留，v2 起存放「万分之一元」
        work_date INTEGER NOT NULL,
        remark TEXT,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        deleted_at INTEGER
      );
      ''',
      '''
      CREATE TABLE time_records (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        company_id INTEGER NOT NULL,
        minutes INTEGER NOT NULL,
        hourly_rate_cents INTEGER NOT NULL,
        work_date INTEGER NOT NULL,
        remark TEXT,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        deleted_at INTEGER
      );
      ''',
      'CREATE INDEX idx_categories_company ON categories(company_id);',
      'CREATE INDEX idx_piece_company_date ON piece_records(company_id, work_date);',
      'CREATE INDEX idx_time_company_date ON time_records(company_id, work_date);',
      'CREATE INDEX idx_piece_deleted ON piece_records(deleted_at);',
      'CREATE INDEX idx_time_deleted ON time_records(deleted_at);',
      'CREATE INDEX idx_categories_deleted ON categories(deleted_at);',
      'CREATE INDEX idx_companies_deleted ON companies(deleted_at);',
    ];
    for (final s in batchStatements) {
      await db.execute(s);
    }
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      // v2：计件单价由「分」改为「万分之一元」，原有数据 ×100 保持金额不变。
      // 列名沿用 unit_price_cents（改列名在低版本 Android 的 SQLite 上不可用）。
      await db.execute(
          'UPDATE categories SET unit_price_cents = unit_price_cents * 100;');
      await db.execute(
          'UPDATE piece_records SET unit_price_cents = unit_price_cents * 100;');
    }
  }

  /// 确保数据库已打开并返回文件路径（WebDAV 备份/恢复前调用）。
  Future<String> ensureDbPath() async {
    await database;
    return _dbPath!;
  }

  /// 本地是否已有数据（公司 / 品类 / 记录任一），用于避免空库覆盖远端备份。
  Future<bool> hasData() async {
    final db = await database;
    final rows = await db.rawQuery('''
      SELECT (SELECT COUNT(*) FROM companies) +
             (SELECT COUNT(*) FROM categories) +
             (SELECT COUNT(*) FROM piece_records) +
             (SELECT COUNT(*) FROM time_records) AS n
    ''');
    return ((rows.first['n'] as num?) ?? 0) > 0;
  }

  /// 关闭当前数据库连接（恢复远程数据覆盖文件前调用）。
  Future<void> close() async {
    await _db?.close();
    _db = null;
  }

  /// 关闭并重新打开（覆盖数据库文件后调用）。
  Future<Database> reopen() async {
    await close();
    return database;
  }

  /// 当前数据库文件的最后修改时间（用于同步冲突比对）。
  Future<DateTime?> lastModified() async {
    final path = _dbPath ?? await _resolvePath();
    final f = File(path);
    if (!await f.exists()) return null;
    return f.lastModified();
  }
}
