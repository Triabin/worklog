import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/models/category.dart';
import '../../core/models/piece_record.dart';
import '../../core/utils/app_date.dart';
import '../../core/utils/money.dart';
import '../../providers/app_providers.dart';
import '../../providers/data_providers.dart';
import '../../widgets/date_selector.dart';
import '../../widgets/common_widgets.dart';

class PiecePage extends ConsumerWidget {
  const PiecePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final companyAsync = ref.watch(currentCompanyProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('计件'),
        actions: [
          IconButton(
            tooltip: '管理品类',
            icon: const Icon(Icons.playlist_add_check_outlined),
            onPressed: () => context.push('/companies'),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/piece/category'),
        icon: const Icon(Icons.add),
        label: const Text('添加品类'),
      ),
      body: companyAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('出错：$e')),
        data: (company) {
          if (company == null) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('请先选择公司'),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: () => context.push('/companies'),
                    child: const Text('去管理公司'),
                  ),
                ],
              ),
            );
          }
          final catsAsync = ref.watch(categoriesProvider(company.id!));
          return catsAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(child: Text('出错：$e')),
            data: (cats) {
              if (cats.isEmpty) {
                return const Center(
                  child: Padding(
                    padding: EdgeInsets.all(32),
                    child: Text('还没有品类，点右下角添加一个吧'),
                  ),
                );
              }
              return GridView.builder(
                padding: const EdgeInsets.all(12),
                gridDelegate:
                    const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  childAspectRatio: 0.8,
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                ),
                itemCount: cats.length,
                itemBuilder: (context, i) =>
                    _CategoryCard(category: cats[i]),
              );
            },
          );
        },
      ),
    );
  }
}

class _CategoryCard extends ConsumerWidget {
  final Category category;
  const _CategoryCard({required this.category});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _showQuantitySheet(context, ref),
        onLongPress: () => _showMenu(context, ref),
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Column(
            children: [
              // 图片铺满卡片剩余空间，右上角小徽标可全屏预览；
              // 点图片本身仍是记件，避免选品类时误触
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CategoryImage(
                        relativePath: category.imagePath, size: null),
                    Align(
                      alignment: Alignment.topRight,
                      child: CategoryImagePreviewBadge(
                          relativePath: category.imagePath),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Text(
                category.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontSize: 15, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 2),
              Text(
                '¥${Money.formatUnitPrice(category.unitPriceUnits)}/件',
                style:
                    TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showQuantitySheet(BuildContext context, WidgetRef ref) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _QuantitySheet(category: category),
    );
    if (saved == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('已记录'), duration: Duration(seconds: 1)),
      );
    }
  }

  Future<void> _showMenu(BuildContext context, WidgetRef ref) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.edit),
              title: const Text('编辑品类'),
              onTap: () => Navigator.pop(context, 'edit'),
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline, color: Colors.red),
              title: const Text('删除品类', style: TextStyle(color: Colors.red)),
              onTap: () => Navigator.pop(context, 'delete'),
            ),
          ],
        ),
      ),
    );
    if (action == 'edit' && context.mounted) {
      context.push('/piece/category?id=${category.id}');
    } else if (action == 'delete' && context.mounted) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (_) => AlertDialog(
          title: const Text('删除品类'),
          content: Text('确定删除「${category.name}」吗？已记录的数据会一并移入回收站。'),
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
        await ref.read(categoryRepositoryProvider).softDelete(category.id!);
        ref.invalidate(categoriesProvider(category.companyId));
        invalidateDataProviders(ref);
        triggerAutoSync(ref);
      }
    }
  }
}

class _QuantitySheet extends ConsumerStatefulWidget {
  final Category category;
  const _QuantitySheet({required this.category});

  @override
  ConsumerState<_QuantitySheet> createState() => _QuantitySheetState();
}

class _QuantitySheetState extends ConsumerState<_QuantitySheet> {
  late final TextEditingController _qtyCtrl;
  DateTime _date = AppDate.nowDateOnly();
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _qtyCtrl = TextEditingController(text: '1');
  }

  @override
  void dispose() {
    _qtyCtrl.dispose();
    super.dispose();
  }

  double get _qty => double.tryParse(_qtyCtrl.text.trim()) ?? 0;

  void _change(double delta) {
    final next = (_qty + delta).clamp(0, 99999);
    _qtyCtrl.text = next == next.roundToDouble()
        ? next.toInt().toString()
        : next.toString();
    setState(() {});
  }

  Future<void> _save() async {
    final qty = _qty;
    if (qty <= 0) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('数量要大于 0')));
      return;
    }
    setState(() => _saving = true);
    final now = DateTime.now().millisecondsSinceEpoch;
    final record = PieceRecord(
      companyId: widget.category.companyId,
      categoryId: widget.category.id!,
      categoryNameSnapshot: widget.category.name,
      quantity: qty,
      unitPriceUnits: widget.category.unitPriceUnits,
      workDate: AppDate.toMs(_date),
      createdAt: now,
      updatedAt: now,
    );
    await ref.read(recordRepositoryProvider).insertPiece(record);
    invalidateDataProviders(ref);
    triggerAutoSync(ref);
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final amount =
        (widget.category.unitPriceUnits * _qty / Money.unitsPerCent).round();
    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CategoryImage(relativePath: widget.category.imagePath, size: 56),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(widget.category.name,
                        style: const TextStyle(
                            fontSize: 18, fontWeight: FontWeight.w600)),
                    Text(
                        '单价 ¥${Money.formatUnitPrice(widget.category.unitPriceUnits)}/件'),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Text('数量', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Row(
            children: [
              IconButton.filled(
                onPressed: () => _change(-1),
                icon: const Icon(Icons.remove),
                iconSize: 28,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _qtyCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                      decimal: true),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 28, fontWeight: FontWeight.bold),
                  decoration: const InputDecoration(
                    hintText: '数量',
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 12),
              IconButton.filled(
                onPressed: () => _change(1),
                icon: const Icon(Icons.add),
                iconSize: 28,
              ),
            ],
          ),
          const SizedBox(height: 12),
          QuickDateSelector(value: _date, onChanged: (d) {
            setState(() => _date = d);
          }),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('合计', style: TextStyle(fontSize: 18)),
              Text(Money.formatWithSymbol(amount),
                  style: const TextStyle(
                      fontSize: 24, fontWeight: FontWeight.bold)),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _saving ? null : _save,
              child: _saving
                  ? const SizedBox(
                      height: 22,
                      width: 22,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('保存'),
            ),
          ),
        ],
      ),
    );
  }
}
