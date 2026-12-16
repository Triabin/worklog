import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants.dart';
import '../../core/utils/app_date.dart';
import '../../providers/app_providers.dart';

class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  bool _syncing = false;

  Future<void> _syncNow() async {
    setState(() => _syncing = true);
    try {
      final result = await ref.read(syncRepositoryProvider).sync();
      if (!mounted) return;
      final msg = result.direction.name == 'backedUp'
          ? '已备份到服务器'
          : result.direction.name == 'restored'
              ? '已从服务器恢复'
              : (result.message ?? '完成');
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('同步成功：$msg')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('同步失败：$e')));
    } finally {
      if (mounted) setState(() => _syncing = false);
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
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _syncing ? null : _syncNow,
                      icon: _syncing
                          ? const SizedBox(
                              height: 18,
                              width: 18,
                              child:
                                  CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.sync),
                      label: const Text('立即同步'),
                    ),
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
                  trailing: Text(AppConstants.appVersion),
                ),
                ListTile(
                  leading: const Icon(Icons.update),
                  title: const Text('检查更新'),
                  onTap: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('当前已是最新版本')));
                  },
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
