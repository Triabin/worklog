import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/models/company.dart';
import '../../core/utils/money.dart';
import '../../providers/app_providers.dart';
import '../../providers/data_providers.dart';
import '../../widgets/common_widgets.dart';

class CompanyDetailPage extends ConsumerStatefulWidget {
  final int? companyId;
  const CompanyDetailPage({super.key, this.companyId});

  @override
  ConsumerState<CompanyDetailPage> createState() => _CompanyDetailPageState();
}

class _CompanyDetailPageState extends ConsumerState<CompanyDetailPage> {
  final _nameCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _rateCtrl = TextEditingController();
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _addressCtrl.dispose();
    _phoneCtrl.dispose();
    _rateCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (widget.companyId != null) {
      final c = await ref
          .read(companyRepositoryProvider)
          .getById(widget.companyId!);
      if (c != null) {
        _nameCtrl.text = c.name;
        _addressCtrl.text = c.address ?? '';
        _phoneCtrl.text = c.phone ?? '';
        _rateCtrl.text = Money.format(c.defaultHourlyRateCents);
      }
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _save() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('请填写公司名称')));
      return;
    }
    final rate = Money.tryParseCents(_rateCtrl.text) ?? 0;
    setState(() => _saving = true);
    final now = DateTime.now().millisecondsSinceEpoch;
    final repo = ref.read(companyRepositoryProvider);
    int companyId;
    if (widget.companyId == null) {
      companyId = await repo.insert(Company(
        name: name,
        address: _addressCtrl.text.trim().isEmpty ? null : _addressCtrl.text.trim(),
        phone: _phoneCtrl.text.trim().isEmpty ? null : _phoneCtrl.text.trim(),
        defaultHourlyRateCents: rate,
        createdAt: now,
        updatedAt: now,
      ));
      // 第一家公司自动设为当前+默认
      final list = await repo.all();
      if (list.length == 1) {
        await ref.read(currentCompanyIdProvider.notifier).setDefault(companyId);
      }
    } else {
      companyId = widget.companyId!;
      await repo.update(Company(
        id: companyId,
        name: name,
        address: _addressCtrl.text.trim().isEmpty ? null : _addressCtrl.text.trim(),
        phone: _phoneCtrl.text.trim().isEmpty ? null : _phoneCtrl.text.trim(),
        defaultHourlyRateCents: rate,
        createdAt: now,
        updatedAt: now,
      ));
    }
    invalidateDataProviders(ref);
    triggerAutoSync(ref);
    if (mounted) context.pop();
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('删除公司'),
        content: const Text('确定删除吗？品类与记录会移入回收站。'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('取消')),
          FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Colors.red),
              onPressed: () => Navigator.pop(context, true),
              child: const Text('删除')),
        ],
      ),
    );
    if (ok == true) {
      await ref.read(companyRepositoryProvider).softDelete(widget.companyId!);
      final cur = ref.read(currentCompanyIdProvider);
      if (cur == widget.companyId) {
        await ref.read(currentCompanyIdProvider.notifier).setCurrent(null);
      }
      // 默认公司被删除时一并清空，避免下次启动指向已删除的公司
      final settings = ref.read(settingsRepositoryProvider);
      if (settings.defaultCompanyId == widget.companyId) {
        await settings.setDefaultCompanyId(null);
      }
      invalidateDataProviders(ref);
      triggerAutoSync(ref);
      if (mounted) context.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.companyId == null ? '添加公司' : '编辑公司'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                TextField(
                  controller: _nameCtrl,
                  decoration: const InputDecoration(
                    labelText: '公司名称 *',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _addressCtrl,
                  decoration: const InputDecoration(labelText: '公司地址（选填）'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _phoneCtrl,
                  decoration: const InputDecoration(labelText: '公司电话（选填）'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _rateCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                      decimal: true),
                  decoration: const InputDecoration(
                    labelText: '默认工时单价（元/小时）',
                    prefixText: '¥ ',
                  ),
                ),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: _saving ? null : _save,
                  child: const Text('保存'),
                ),
                if (widget.companyId != null) ...[
                  const SizedBox(height: 24),
                  const Divider(),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('品类',
                          style: TextStyle(
                              fontSize: 18, fontWeight: FontWeight.w600)),
                      TextButton.icon(
                        onPressed: () => context
                            .push('/piece/category?companyId=${widget.companyId}'),
                        icon: const Icon(Icons.add),
                        label: const Text('添加品类'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  _CategoryList(companyId: widget.companyId!),
                  const SizedBox(height: 24),
                  OutlinedButton.icon(
                    onPressed: _delete,
                    icon: const Icon(Icons.delete_outline, color: Colors.red),
                    label: const Text('删除公司',
                        style: TextStyle(color: Colors.red)),
                  ),
                ],
              ],
            ),
    );
  }
}

class _CategoryList extends ConsumerWidget {
  final int companyId;
  const _CategoryList({required this.companyId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(categoriesProvider(companyId));
    return async.when(
      loading: () => const Padding(
        padding: EdgeInsets.all(16),
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (e, _) => Text('出错：$e'),
      data: (list) {
        if (list.isEmpty) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Center(child: Text('暂无品类')),
          );
        }
        return Card(
          child: Column(
            children: [
              for (final c in list)
                ListTile(
                  leading: CategoryImage(relativePath: c.imagePath, size: 40),
                  title: Text(c.name),
                  subtitle:
                      Text('¥${Money.formatUnitPrice(c.unitPriceUnits)}/件'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () =>
                      context.push('/piece/category?id=${c.id}'),
                ),
            ],
          ),
        );
      },
    );
  }
}
