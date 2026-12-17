import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants.dart';
import '../../core/models/webdav_config.dart';
import '../../data/database/app_database.dart';
import '../../providers/app_providers.dart';
import '../../providers/data_providers.dart';

class WebdavConfigPage extends ConsumerStatefulWidget {
  /// 首次启动引导进入时，保存配置后直接尝试从服务器恢复数据
  final bool restoreAfterConfigure;
  const WebdavConfigPage({super.key, this.restoreAfterConfigure = false});

  @override
  ConsumerState<WebdavConfigPage> createState() => _WebdavConfigPageState();
}

class _WebdavConfigPageState extends ConsumerState<WebdavConfigPage> {
  final _urlCtrl = TextEditingController();
  final _userCtrl = TextEditingController();
  final _pwdCtrl = TextEditingController();
  final _folderCtrl = TextEditingController();
  bool _testing = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final s = ref.read(settingsRepositoryProvider);
    _urlCtrl.text = s.webdavUrl ?? '';
    _userCtrl.text = s.webdavUser ?? '';
    _pwdCtrl.text = s.webdavPassword ?? '';
    _folderCtrl.text = s.webdavFolder ?? AppConstants.defaultRemoteFolder;
  }

  @override
  void dispose() {
    _urlCtrl.dispose();
    _userCtrl.dispose();
    _pwdCtrl.dispose();
    _folderCtrl.dispose();
    super.dispose();
  }

  WebdavConfig get _config => WebdavConfig(
        url: _urlCtrl.text.trim(),
        user: _userCtrl.text,
        password: _pwdCtrl.text,
        folder: _folderCtrl.text,
      );

  Future<void> _test() async {
    setState(() => _testing = true);
    final (ok, err) =
        await ref.read(syncRepositoryProvider).testConnection(_config);
    if (!mounted) return;
    setState(() => _testing = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(ok ? '连接成功' : '连接失败：${err ?? '未知错误'}'),
      backgroundColor: ok ? Colors.green : Colors.red,
    ));
  }

  /// 校验并保存 WebDAV 配置，返回是否成功
  Future<bool> _persistConfig() async {
    if (_urlCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('请填写 WebDAV 地址')));
      return false;
    }
    await ref.read(settingsRepositoryProvider).setWebdav(
          url: _urlCtrl.text.trim(),
          user: _userCtrl.text,
          password: _pwdCtrl.text,
          folder: _folderCtrl.text,
        );
    return true;
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    if (!await _persistConfig()) {
      if (mounted) setState(() => _saving = false);
      return;
    }
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('已保存')));
      context.pop();
    }
  }

  Future<void> _saveAndRestore() async {
    setState(() => _saving = true);
    try {
      if (!await _persistConfig()) return;
      // 本地已有数据时先确认，避免误覆盖
      if (await AppDatabase.instance.hasData()) {
        if (!mounted) return;
        final ok = await _confirmOverwrite();
        if (ok != true) return;
      }
      await ref.read(syncRepositoryProvider).restore();
      invalidateDataProviders(ref);
      ref.invalidate(categoriesProvider);
      ref.invalidate(currentCompanyIdProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('已从服务器恢复数据')));
      context.pop(true);
    } catch (e) {
      if (!mounted) return;
      final msg = e.toString().replaceFirst('Exception: ', '');
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('恢复失败：$msg'),
        backgroundColor: Colors.red,
      ));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<bool?> _confirmOverwrite() {
    return showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('从服务器恢复数据'),
        content: const Text('服务器上的备份会覆盖当前设备上的数据，确定继续吗？'),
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
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
          title: Text(widget.restoreAfterConfigure ? '从服务器恢复数据' : 'WebDAV 配置')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (widget.restoreAfterConfigure) ...[
            Text(
              '填写之前备份数据时使用的 WebDAV 配置，保存后会从服务器拉取备份并覆盖本机数据。',
              style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 16),
          ],
          TextField(
            controller: _urlCtrl,
            decoration: const InputDecoration(
              labelText: '服务器地址 *',
              hintText: 'https://dav.example.com/',
            ),
            keyboardType: TextInputType.url,
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _userCtrl,
            decoration: const InputDecoration(labelText: '用户名'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _pwdCtrl,
            decoration: const InputDecoration(labelText: '密码'),
            obscureText: true,
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _folderCtrl,
            decoration: InputDecoration(
              labelText: '远程文件夹',
              hintText: AppConstants.defaultRemoteFolder,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '配置好后会在服务器上的该文件夹中保存 worklog.db 作为备份；覆盖前旧文件会保留为 .bak。',
            style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
          ),
          const SizedBox(height: 20),
          OutlinedButton.icon(
            onPressed: _testing ? null : _test,
            icon: _testing
                ? const SizedBox(
                    height: 18,
                    width: 18,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.wifi),
            label: const Text('测试连接'),
          ),
          const SizedBox(height: 12),
          if (widget.restoreAfterConfigure)
            FilledButton.icon(
              onPressed: _saving ? null : _saveAndRestore,
              icon: _saving
                  ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.cloud_download_outlined),
              label: const Text('保存并恢复数据'),
            )
          else
            FilledButton(
              onPressed: _saving ? null : _save,
              child: const Text('保存'),
            ),
        ],
      ),
    );
  }
}
