import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants.dart';
import '../../providers/app_providers.dart';

/// 首次启动引导：直接开始，或先配置 WebDAV 从服务器恢复已有数据。
class WelcomePage extends ConsumerStatefulWidget {
  const WelcomePage({super.key});

  @override
  ConsumerState<WelcomePage> createState() => _WelcomePageState();
}

class _WelcomePageState extends ConsumerState<WelcomePage> {
  bool _busy = false;

  Future<void> _start() async {
    setState(() => _busy = true);
    await ref.read(settingsRepositoryProvider).setOnboarded(true);
    if (mounted) context.go('/');
  }

  Future<void> _restoreFromWebdav() async {
    final restored = await context.push<bool>('/settings/webdav?restore=1');
    if (restored == true && mounted) {
      await ref.read(settingsRepositoryProvider).setOnboarded(true);
      if (mounted) context.go('/');
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(),
              Center(
                child: Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(
                    color: scheme.primaryContainer,
                    borderRadius: BorderRadius.circular(28),
                  ),
                  child: Icon(Icons.punch_clock,
                      size: 56, color: scheme.onPrimaryContainer),
                ),
              ),
              const SizedBox(height: 24),
              Text(
                AppConstants.appName,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 30, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 10),
              Text(
                '计件、计时工资，随手记清楚',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 15, color: Colors.grey.shade600),
              ),
              const Spacer(),
              FilledButton.icon(
                onPressed: _busy ? null : _start,
                icon: const Icon(Icons.rocket_launch_outlined),
                label: const Text('直接开始'),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _busy ? null : _restoreFromWebdav,
                icon: const Icon(Icons.cloud_download_outlined),
                label: const Text('配置 WebDAV 并恢复数据'),
              ),
              const SizedBox(height: 16),
              Text(
                '之前在别的手机备份过？在这里填好 WebDAV 配置，'
                '即可把服务器上的备份恢复到本机，再开始使用。',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }
}
