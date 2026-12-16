import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants.dart';
import '../../core/models/webdav_config.dart';
import '../../providers/app_providers.dart';

class WebdavConfigPage extends ConsumerStatefulWidget {
  const WebdavConfigPage({super.key});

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

  Future<void> _save() async {
    if (_urlCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('请填写 WebDAV 地址')));
      return;
    }
    setState(() => _saving = true);
    await ref.read(settingsRepositoryProvider).setWebdav(
          url: _urlCtrl.text.trim(),
          user: _userCtrl.text,
          password: _pwdCtrl.text,
          folder: _folderCtrl.text,
        );
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('已保存')));
      context.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('WebDAV 配置')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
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
            '配置好后会在服务器上的该文件夹中保存 worklog.db 作为备份；同步时以较新的文件为准，旧文件会保留为 .bak。',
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
          FilledButton(
            onPressed: _saving ? null : _save,
            child: const Text('保存'),
          ),
        ],
      ),
    );
  }
}
