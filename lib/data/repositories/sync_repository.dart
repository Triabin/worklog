import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:webdav_client/webdav_client.dart' as wd;

import '../../core/constants.dart';
import '../../core/models/webdav_config.dart';
import '../database/app_database.dart';
import 'settings_repository.dart';

/// WebDAV 同步：以数据库文件为单位做「较新者胜」的备份/恢复，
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

  /// 执行同步：远端较新则恢复到本地，否则备份本地到远端。
  Future<SyncResult> sync() async {
    final c = config;
    if (!c.isValid) {
      return const SyncResult(
          direction: SyncDirection.skipped, message: '未配置 WebDAV');
    }
    final client = _client(c);
    client.setConnectTimeout(15000);
    client.setSendTimeout(60000);
    client.setReceiveTimeout(60000);

    try {
      await client.ping();
      await client.mkdirAll(_remotePath(c, ''));

      final dbPath = AppDatabase.instance.dbPath;
      final localFile = File(dbPath);
      final localMtime = localFile.existsSync()
          ? await localFile.lastModified()
          : DateTime.fromMillisecondsSinceEpoch(0);

      // 读取远端文件信息
      DateTime? remoteMtime;
      try {
        final f = await client.readProps(_remotePath(c));
        remoteMtime = f.mTime;
      } catch (_) {
        remoteMtime = null; // 不存在
      }

      if (remoteMtime != null && remoteMtime.isAfter(localMtime)) {
        await _restore(client, c, dbPath);
        await _settings.setLastSyncAt(DateTime.now().millisecondsSinceEpoch);
        await _settings.setLastSyncError(null);
        return SyncResult(
          direction: SyncDirection.restored,
          localMtime: localMtime,
          remoteMtime: remoteMtime,
        );
      } else {
        await _backup(client, c, dbPath, remoteExists: remoteMtime != null);
        await _settings.setLastSyncAt(DateTime.now().millisecondsSinceEpoch);
        await _settings.setLastSyncError(null);
        return SyncResult(
          direction: SyncDirection.backedUp,
          localMtime: localMtime,
          remoteMtime: remoteMtime,
        );
      }
    } catch (e) {
      await _settings.setLastSyncError(e.toString());
      rethrow;
    }
  }

  Future<void> _backup(
      wd.Client client, WebdavConfig c, String dbPath,
      {required bool remoteExists}) async {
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
    await File(tempPath).copy(dbPath);
    await File(tempPath).delete();
    await AppDatabase.instance.reopen();
  }
}
