import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:webdav_client/webdav_client.dart' as wd;

import '../../core/constants.dart';
import '../../core/models/webdav_config.dart';
import '../database/app_database.dart';
import 'settings_repository.dart';

/// WebDAV 同步：以数据库文件为单位做备份/恢复，
/// 覆盖前保留旧文件备份（远端 .bak，本地 .local.bak）。
class SyncRepository {
  SyncRepository(this._settings);
  final SettingsRepository _settings;

  WebdavConfig get config => WebdavConfig(
        url: _settings.webdavUrl ?? '',
        user: _settings.webdavUser ?? '',
        password: _settings.webdavPassword ?? '',
        folder: _settings.webdavFolder ?? '',
      );

  wd.Client _client(WebdavConfig c) => wd.newClient(
        c.url,
        user: c.user,
        password: c.password,
        debug: false,
      );

  wd.Client _longTimeoutClient(WebdavConfig c) {
    final client = _client(c);
    client.setConnectTimeout(15000);
    client.setSendTimeout(60000);
    client.setReceiveTimeout(60000);
    return client;
  }

  /// 测试连接：仅 ping 根目录
  Future<(bool ok, String? error)> testConnection(WebdavConfig c) async {
    if (!c.isValid) return (false, '请先填写 WebDAV 地址');
    try {
      final client = _client(c);
      client.setConnectTimeout(10000);
      client.setReceiveTimeout(10000);
      await client.ping();
      return (true, null);
    } catch (e) {
      return (false, e.toString());
    }
  }

  String _remotePath(WebdavConfig c, [String name = AppConstants.remoteDbFileName]) {
    return '/${c.normalizedFolder}/$name';
  }

  /// 远端备份文件的修改时间；不存在或读取失败返回 null。
  Future<DateTime?> readRemoteMtime(wd.Client client, WebdavConfig c) async {
    try {
      final f = await client.readProps(_remotePath(c));
      return f.mTime;
    } catch (_) {
      return null;
    }
  }

  /// 智能同步：远端较新或本地还没有数据时恢复，否则备份本地到远端。
  Future<SyncResult> sync() async {
    final c = config;
    if (!c.isValid) {
      return const SyncResult(
          direction: SyncDirection.skipped, message: '未配置 WebDAV');
    }
    final client = _longTimeoutClient(c);

    try {
      await client.ping();
      await client.mkdirAll(_remotePath(c, ''));

      final dbPath = await AppDatabase.instance.ensureDbPath();
      // 先把 WAL 内容落盘，保证与远端比较的是最新状态
      await _flushToDisk();
      final localFile = File(dbPath);
      final localMtime = localFile.existsSync()
          ? await localFile.lastModified()
          : DateTime.fromMillisecondsSinceEpoch(0);
      final remoteMtime = await readRemoteMtime(client, c);
      final localHasData = await AppDatabase.instance.hasData();

      // 本地是空库（如刚装好）时绝不覆盖远端，改为从远端恢复。
      if (remoteMtime != null &&
          (remoteMtime.isAfter(localMtime) || !localHasData)) {
        await _restore(client, c, dbPath);
        await _afterRestore();
        return SyncResult(
          direction: SyncDirection.restored,
          localMtime: localMtime,
          remoteMtime: remoteMtime,
        );
      }
      if (remoteMtime == null && !localHasData) {
        return const SyncResult(
            direction: SyncDirection.skipped, message: '本地和服务器都还没有数据');
      }
      await _backup(client, c, dbPath, remoteExists: remoteMtime != null);
      await _afterBackup();
      return SyncResult(
        direction: SyncDirection.backedUp,
        localMtime: localMtime,
        remoteMtime: remoteMtime,
      );
    } catch (e) {
      await _settings.setLastSyncError(e.toString());
      rethrow;
    }
  }

  /// 强制把本地数据库备份到远端（旧备份会保留为 .bak）。
  Future<SyncResult> backup() async {
    final c = config;
    if (!c.isValid) {
      return const SyncResult(
          direction: SyncDirection.skipped, message: '未配置 WebDAV');
    }
    final client = _longTimeoutClient(c);
    try {
      await client.ping();
      await client.mkdirAll(_remotePath(c, ''));

      final dbPath = await AppDatabase.instance.ensureDbPath();
      final localFile = File(dbPath);
      final localMtime = localFile.existsSync()
          ? await localFile.lastModified()
          : DateTime.fromMillisecondsSinceEpoch(0);
      final remoteMtime = await readRemoteMtime(client, c);

      await _backup(client, c, dbPath, remoteExists: remoteMtime != null);
      await _afterBackup();
      return SyncResult(
        direction: SyncDirection.backedUp,
        localMtime: localMtime,
        remoteMtime: remoteMtime,
      );
    } catch (e) {
      await _settings.setLastSyncError(e.toString());
      rethrow;
    }
  }

  /// 强制从远端恢复（覆盖本地，旧本地文件保留为 .local.bak）。
  Future<SyncResult> restore() async {
    final c = config;
    if (!c.isValid) {
      return const SyncResult(
          direction: SyncDirection.skipped, message: '未配置 WebDAV');
    }
    final client = _longTimeoutClient(c);
    try {
      await client.ping();
      await client.mkdirAll(_remotePath(c, ''));

      final remoteMtime = await readRemoteMtime(client, c);
      if (remoteMtime == null) {
        throw Exception('服务器上没有找到备份文件');
      }
      final dbPath = await AppDatabase.instance.ensureDbPath();
      final localFile = File(dbPath);
      final localMtime = localFile.existsSync()
          ? await localFile.lastModified()
          : DateTime.fromMillisecondsSinceEpoch(0);

      await _restore(client, c, dbPath);
      await _afterRestore();
      return SyncResult(
        direction: SyncDirection.restored,
        localMtime: localMtime,
        remoteMtime: remoteMtime,
      );
    } catch (e) {
      await _settings.setLastSyncError(e.toString());
      rethrow;
    }
  }

  Future<void> _afterBackup() async {
    await _settings.setLastSyncAt(DateTime.now().millisecondsSinceEpoch);
    await _settings.setLastSyncError(null);
  }

  Future<void> _afterRestore() async {
    await _settings.setLastSyncAt(DateTime.now().millisecondsSinceEpoch);
    await _settings.setLastSyncError(null);
    // 恢复后本地当前公司 id 可能已不存在，重新指向一个有效的公司
    await _reconcileCurrentCompany();
  }

  /// 恢复数据后校正「当前公司」，避免指向已不存在的 id。
  Future<void> _reconcileCurrentCompany() async {
    final db = await AppDatabase.instance.database;
    final rows = await db.query(
      'companies',
      columns: ['id'],
      where: 'deleted_at IS NULL',
      orderBy: 'id ASC',
    );
    final ids = rows.map((r) => r['id'] as int).toList();
    final current = _settings.currentCompanyId;
    if (current != null && ids.contains(current)) return;
    final fallback = _settings.defaultCompanyId;
    if (fallback != null && ids.contains(fallback)) {
      await _settings.setCurrentCompanyId(fallback);
    } else {
      await _settings
          .setCurrentCompanyId(ids.isEmpty ? null : ids.first);
    }
  }

  /// 把 WAL 中的内容落盘，确保上传和 mtime 比较用的都是最新数据。
  Future<void> _flushToDisk() async {
    try {
      final db = await AppDatabase.instance.database;
      await db.rawQuery('PRAGMA wal_checkpoint(FULL)');
    } catch (_) {
      // 非 WAL 模式下为空操作，忽略
    }
  }

  Future<void> _backup(
      wd.Client client, WebdavConfig c, String dbPath,
      {required bool remoteExists}) async {
    // 先把 WAL 中的内容落盘，确保上传的是最新数据
    await _flushToDisk();
    // 先把远端旧文件改名为 .bak（覆盖）
    if (remoteExists) {
      try {
        await client.rename(
            _remotePath(c), _remotePath(c, '${AppConstants.remoteDbFileName}.bak'), true);
      } catch (_) {
        // 改名失败不阻断上传
      }
    }
    await client.writeFromFile(dbPath, _remotePath(c));
  }

  Future<void> _restore(
      wd.Client client, WebdavConfig c, String dbPath) async {
    final dir = await getApplicationDocumentsDirectory();
    final tempPath = p.join(dir.path, '${AppConstants.dbFileName}.download');

    // 下载到临时文件
    await client.read2File(_remotePath(c), tempPath);

    // 关闭数据库后覆盖
    await AppDatabase.instance.close();
    final target = File(dbPath);
    if (target.existsSync()) {
      await target.copy('$dbPath.local.bak');
      await target.delete();
    }
    // 清掉旧库的 WAL/SHM 附属文件，避免其与新库不匹配导致数据异常
    for (final suffix in const ['-wal', '-shm']) {
      final f = File('$dbPath$suffix');
      if (f.existsSync()) await f.delete();
    }
    await File(tempPath).copy(dbPath);
    await File(tempPath).delete();
    await AppDatabase.instance.reopen();
  }
}
