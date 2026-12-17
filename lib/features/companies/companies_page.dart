import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/models/company.dart';
import '../../core/utils/money.dart';
import '../../providers/app_providers.dart';
import '../../providers/data_providers.dart';

class CompaniesPage extends ConsumerWidget {
  const CompaniesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(companiesProvider);
    final currentId = ref.watch(currentCompanyIdProvider);
    final defaultId = ref.watch(settingsRepositoryProvider).defaultCompanyId;
    return Scaffold(
      appBar: AppBar(title: const Text('公司管理')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/companies/detail'),
        icon: const Icon(Icons.add),
        label: const Text('添加公司'),
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('出错：$e')),
        data: (list) {
          if (list.isEmpty) {
            return const Center(child: Text('还没有公司，点右下角添加'));
          }
          return ListView.separated(
            padding: const EdgeInsets.all(12),
            itemCount: list.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, i) {
              final c = list[i];
              return Card(
                child: ListTile(
                  onTap: () => context.push('/companies/detail?id=${c.id}'),
                  leading: CircleAvatar(
                    child: Text(c.name.isNotEmpty ? c.name[0] : '?'),
                  ),
                  title: Row(
                    children: [
                      Flexible(child: Text(c.name)),
                      const SizedBox(width: 6),
                      if (c.id == currentId)
                        const Chip(
                          label: Text('当前', style: TextStyle(fontSize: 11)),
                          visualDensity: VisualDensity.compact,
                        ),
                      if (c.id == defaultId)
                        const Icon(Icons.star,
                            size: 18, color: Colors.amber),
                    ],
                  ),
                  subtitle: Text([
                    if ((c.address ?? '').isNotEmpty) c.address,
                    if ((c.phone ?? '').isNotEmpty) c.phone,
                    '默认工时 ¥${Money.format(c.defaultHourlyRateCents)}/h',
                  ].join(' · ')),
                  trailing: PopupMenuButton<String>(
                    onSelected: (v) => _onMenu(context, ref, c, v),
                    itemBuilder: (_) => [
                      const PopupMenuItem(value: 'current', child: Text('设为当前')),
                      const PopupMenuItem(value: 'default', child: Text('设为默认')),
                      const PopupMenuItem(value: 'edit', child: Text('编辑')),
                      const PopupMenuItem(
                          value: 'delete',
                          child: Text('删除', style: TextStyle(color: Colors.red))),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  Future<void> _onMenu(
      BuildContext context, WidgetRef ref, Company c, String v) async {
    switch (v) {
      case 'current':
        await ref.read(currentCompanyIdProvider.notifier).setCurrent(c.id);
        invalidateDataProviders(ref);
        break;
      case 'default':
        await ref.read(currentCompanyIdProvider.notifier).setDefault(c.id);
        invalidateDataProviders(ref);
        break;
      case 'edit':
        if (context.mounted) context.push('/companies/detail?id=${c.id}');
        break;
      case 'delete':
        final ok = await showDialog<bool>(
          context: context,
          builder: (_) => AlertDialog(
            title: const Text('删除公司'),
            content: Text('确定删除「${c.name}」吗？该公司的品类与记录都会移入回收站。'),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('取消')),
              FilledButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('删除')),
            ],
          ),
        );
        if (ok == true) {
          await ref.read(companyRepositoryProvider).softDelete(c.id!);
          // 若删的是当前公司，清空当前
          final cur = ref.read(currentCompanyIdProvider);
          if (cur == c.id) {
            await ref.read(currentCompanyIdProvider.notifier).setCurrent(null);
          }
          // 默认公司被删除时一并清空，避免下次启动指向已删除的公司
          final settings = ref.read(settingsRepositoryProvider);
          if (settings.defaultCompanyId == c.id) {
            await settings.setDefaultCompanyId(null);
          }
          invalidateDataProviders(ref);
          triggerAutoSync(ref);
        }
        break;
    }
  }
}
