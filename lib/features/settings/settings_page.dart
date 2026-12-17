import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../core/constants.dart';
import '../../core/models/app_update.dart';
import '../../core/utils/app_date.dart';
import '../../core/utils/app_info.dart';
import '../../providers/app_providers.dart';
import '../../providers/data_providers.dart';

class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  bool _syncing = false;
  bool _checkingUpdate = false;

  /// 已安装 APK 的版本名（读系统包信息，与 pubspec 的 version 自动保持一致）
  String _versionName = '';

  @override
  void initState() {
    super.initState();
    _loadVersion();
  }

  Future<void> _loadVersion() async {
    final version = await AppInfo.version();
    if (!mounted) return;
    setState(() => _versionName = version.versionName);
  }

  Future<void> _backupNow() async {
    setState(() => _syncing = true);
    try {
      await ref.read(syncRepositoryProvider).backup();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('已备份到服务器')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('备份失败：$e')));
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  Future<void> _restoreNow() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('从服务器恢复数据'),
        content: const Text('服务器上的备份会覆盖当前设备上的数据（本地旧数据会保留为 worklog.db.local.bak），确定继续吗？'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('取消')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('恢复')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _syncing = true);
    try {
      await ref.read(syncRepositoryProvider).restore();
      invalidateDataProviders(ref);
      ref.invalidate(categoriesProvider);
      ref.invalidate(currentCompanyIdProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('已从服务器恢复数据')));
    } catch (e) {
      if (!mounted) return;
      final msg = e.toString().replaceFirst('Exception: ', '');
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('恢复失败：$msg')));
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  /// 检查更新：拉取版本清单 → 有新版本弹窗 → 应用内下载并拉起安装器
  Future<void> _checkUpdate() async {
    setState(() => _checkingUpdate = true);
    try {
      final version = await AppInfo.version();
      final info = await ref
          .read(updateRepositoryProvider)
          .check(currentVersionCode: version.versionCode);
      if (!mounted) return;
      if (info == null) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('当前已是最新版本')));
        return;
      }
      await _showUpdateDialog(info, version.versionCode);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', ''))));
    } finally {
      if (mounted) setState(() => _checkingUpdate = false);
    }
  }

  Future<void> _showUpdateDialog(
      AppUpdateInfo info, int currentVersionCode) async {
    final force = info.requiresForce(currentVersionCode);
    final go = await showDialog<bool>(
      context: context,
      barrierDismissible: !force,
      builder: (dialogCtx) => AlertDialog(
        title: Text('发现新版本 ${info.versionName}'),
        content: SingleChildScrollView(
          child: Text(
              info.changelog.isEmpty ? '建议更新到最新版本。' : info.changelog),
        ),
        actions: [
          if (!force)
            TextButton(
                onPressed: () => Navigator.pop(dialogCtx, false),
                child: const Text('稍后')),
          FilledButton(
              onPressed: () => Navigator.pop(dialogCtx, true),
              child: const Text('立即更新')),
        ],
      ),
    );
    if (go != true || !mounted) return;
    await _downloadAndInstall(info);
  }

  Future<void> _downloadAndInstall(AppUpdateInfo info) async {
    final navigator = Navigator.of(context, rootNavigator: true);
    final progress = ValueNotifier<double>(0);
    unawaited(showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        title: const Text('正在下载更新'),
        content: ValueListenableBuilder<double>(
          valueListenable: progress,
          builder: (_, value, _) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              LinearProgressIndicator(value: value > 0 ? value : null),
              const SizedBox(height: 12),
              Text(value > 0
                  ? '${(value * 100).toStringAsFixed(0)}%'
                  : '准备下载…'),
            ],
          ),
        ),
      ),
    ));
    try {
      final path = await _download(info, progress);
      navigator.pop();
      if (!mounted) return;
      final started = await AppInfo.installApk(path);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(started
            ? '已开始安装，请按系统提示完成'
            : '请先允许本应用「安装未知应用」，再重新检查更新'),
      ));
    } catch (e) {
      navigator.pop();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content:
              Text('更新失败：${e.toString().replaceFirst('Exception: ', '')}')));
    }
  }

  /// 依次尝试主地址与备用地址，下载 APK 到缓存目录（cacheDir/update/），返回文件路径
  Future<String> _download(
      AppUpdateInfo info, ValueNotifier<double> progress) async {
    Object? lastError;
    for (final url in info.apkUrls) {
      try {
        return await _downloadFrom(url, info.versionName, progress);
      } catch (e) {
        lastError = e;
        progress.value = 0;
      }
    }
    throw Exception('下载失败：$lastError');
  }

  Future<String> _downloadFrom(
      String url, String versionName, ValueNotifier<double> progress) async {
    final tmp = await getTemporaryDirectory();
    final dir = Directory(p.join(tmp.path, 'update'));
    await dir.create(recursive: true);
    final file = File(p.join(dir.path, 'worklog-$versionName.apk'));
    if (await file.exists()) await file.delete();

    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    try {
      final request = await client.getUrl(Uri.parse(url));
      final response = await request.close();
      if (response.statusCode != 200) {
        throw Exception('下载失败（HTTP ${response.statusCode}）');
      }
      final total = response.contentLength;
      final sink = file.openWrite();
      var received = 0;
      try {
        await for (final chunk in response) {
          sink.add(chunk);
          received += chunk.length;
          if (total > 0) progress.value = received / total;
        }
      } finally {
        await sink.close();
      }
      progress.value = 1;
      return file.path;
    } finally {
      client.close(force: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsRepositoryProvider);
    final themeMode = ref.watch(themeModeProvider);
    final lastSync = settings.lastSyncAt;
    final lastError = settings.lastSyncError;
    return Scaffold(
      appBar: AppBar(title: const Text('设置')),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          const _SectionTitle('主题'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: SegmentedButton<ThemeMode>(
                segments: const [
                  ButtonSegment(
                      value: ThemeMode.system,
                      icon: Icon(Icons.brightness_auto),
                      label: Text('跟随系统')),
                  ButtonSegment(
                      value: ThemeMode.light,
                      icon: Icon(Icons.light_mode),
                      label: Text('亮色')),
                  ButtonSegment(
                      value: ThemeMode.dark,
                      icon: Icon(Icons.dark_mode),
                      label: Text('暗色')),
                ],
                selected: {themeMode},
                onSelectionChanged: (s) =>
                    ref.read(themeModeProvider.notifier).set(s.first),
              ),
            ),
          ),
          const SizedBox(height: 8),
          const _SectionTitle('数据同步'),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.cloud_outlined),
                  title: const Text('WebDAV 配置'),
                  subtitle: Text(settings.isWebdavConfigured
                      ? '已配置：${settings.webdavUrl}'
                      : '未配置'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/settings/webdav'),
                ),
                ListTile(
                  leading: const Icon(Icons.history_toggle_off),
                  title: const Text('上次同步'),
                  subtitle: Text(lastSync == null
                      ? '还没有同步过'
                      : '${AppDate.formatDateTime(DateTime.fromMillisecondsSinceEpoch(lastSync))}'
                          '${lastError != null ? ' · 失败：$lastError' : ''}'),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _syncing ? null : _backupNow,
                          icon: _syncing
                              ? const SizedBox(
                                  height: 18,
                                  width: 18,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2))
                              : const Icon(Icons.cloud_upload_outlined),
                          label: const Text('备份到服务器'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _syncing ? null : _restoreNow,
                          icon: const Icon(Icons.cloud_download_outlined),
                          label: const Text('从服务器恢复'),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          const _SectionTitle('数据'),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.ios_share),
                  title: const Text('导出记录 / 查看历史'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/history'),
                ),
                ListTile(
                  leading: const Icon(Icons.delete_outline),
                  title: const Text('回收站'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/recycle-bin'),
                ),
                ListTile(
                  leading: const Icon(Icons.cleaning_services_outlined),
                  title: Text('清理超过 ${AppConstants.defaultRecycleRetentionDays} 天的回收记录'),
                  onTap: () async {
                    await ref
                        .read(recordRepositoryProvider)
                        .purgeExpired(
                            retentionDays:
                                AppConstants.defaultRecycleRetentionDays);
                    invalidateDataProviders(ref);
                    triggerAutoSync(ref);
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('已清理过期记录')));
                    }
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          const _SectionTitle('关于'),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.info_outline),
                  title: const Text('版本'),
                  trailing: Text(_versionName.isEmpty ? '-' : _versionName),
                ),
                ListTile(
                  leading: const Icon(Icons.update),
                  title: const Text('检查更新'),
                  trailing: _checkingUpdate
                      ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : null,
                  onTap: _checkingUpdate ? null : _checkUpdate,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;
  const _SectionTitle(this.text);
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 12, 4, 6),
        child: Text(text,
            style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade700)),
      );
}
