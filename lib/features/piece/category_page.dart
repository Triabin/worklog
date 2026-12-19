import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/models/category.dart';
import '../../core/utils/image_storage.dart';
import '../../core/utils/money.dart';
import '../../providers/app_providers.dart';
import '../../providers/data_providers.dart';
import '../../widgets/common_widgets.dart';

class CategoryPage extends ConsumerStatefulWidget {
  final int? categoryId;
  final int? companyId; // 新增时指定归属公司；为空则取当前公司
  const CategoryPage({super.key, this.categoryId, this.companyId});

  @override
  ConsumerState<CategoryPage> createState() => _CategoryPageState();
}

class _CategoryPageState extends ConsumerState<CategoryPage> {
  final _nameCtrl = TextEditingController();
  final _priceCtrl = TextEditingController();
  String? _imagePath;
  bool _loading = true;
  bool _saving = false;
  int? _companyId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _priceCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    var company = widget.companyId != null
        ? await ref.read(companyRepositoryProvider).getById(widget.companyId!)
        : await ref.read(currentCompanyProvider.future);
    if (company == null) {
      setState(() => _loading = false);
      return;
    }
    _companyId = company.id;
    if (widget.categoryId != null) {
      final cat =
          await ref.read(categoryRepositoryProvider).getById(widget.categoryId!);
      if (cat != null) {
        _nameCtrl.text = cat.name;
        _priceCtrl.text = Money.formatUnitPrice(cat.unitPriceUnits);
        _imagePath = cat.imagePath;
        _companyId = cat.companyId;
      }
    } else {
      // 新增加：默认单价取公司默认工时单价无意义，留空由用户填；名称预生成
      _nameCtrl.text = await _nextAutoName(company.id!);
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<String> _nextAutoName(int companyId) async {
    final cats =
        await ref.read(categoryRepositoryProvider).byCompany(companyId);
    int maxN = 0;
    final reg = RegExp(r'^品类(\d+)$');
    for (final c in cats) {
      final m = reg.firstMatch(c.name);
      if (m != null) {
        final n = int.tryParse(m.group(1)!) ?? 0;
        if (n > maxN) maxN = n;
      }
    }
    return '品类${maxN + 1}';
  }

  Future<void> _pickImage(ImageSource source) async {
    final picker = ImagePicker();
    final x = await picker.pickImage(source: source, imageQuality: 80);
    if (x == null) return;
    final rel = await ImageStorage.save(x);
    setState(() => _imagePath = rel);
  }

  Future<void> _save() async {
    if (_companyId == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('请先选择公司')));
      return;
    }
    var name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      name = await _nextAutoName(_companyId!);
    }
    final priceUnits = Money.tryParseUnitPrice(_priceCtrl.text) ?? 0;
    setState(() => _saving = true);

    final repo = ref.read(categoryRepositoryProvider);
    // 查重（排除自身）
    final existing = await repo.findByName(_companyId!, name);
    final isEditing = widget.categoryId != null;
    if (existing != null && existing.id != widget.categoryId) {
      if (!mounted) return;
      if (isEditing) {
        final confirmed = await _confirmMerge(existing);
        if (confirmed == true) {
          await repo.merge(fromId: widget.categoryId!, toId: existing.id!);
          ref.invalidate(categoriesProvider(_companyId!));
          invalidateDataProviders(ref);
          triggerAutoSync(ref);
          if (mounted) context.pop();
        }
        setState(() => _saving = false);
        return;
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('该品类已存在，长按品类可编辑')));
        setState(() => _saving = false);
        return;
      }
    }

    final now = DateTime.now().millisecondsSinceEpoch;
    if (isEditing) {
      final old = await repo.getById(widget.categoryId!);
      if (old != null) {
        await repo.update(old.copyWith(
          name: name,
          imagePath: _imagePath,
          unitPriceUnits: priceUnits,
          updatedAt: now,
        ));
      }
    } else {
      await repo.insert(Category(
        companyId: _companyId!,
        name: name,
        imagePath: _imagePath,
        unitPriceUnits: priceUnits,
        createdAt: now,
        updatedAt: now,
      ));
    }
    ref.invalidate(categoriesProvider(_companyId!));
    invalidateDataProviders(ref);
    triggerAutoSync(ref);
    if (mounted) context.pop();
  }

  Future<bool?> _confirmMerge(Category existing) async {
    final recRepo = ref.read(recordRepositoryProvider);
    final selfStats = widget.categoryId != null
        ? await recRepo.pieceStatsByCategory(widget.categoryId!)
        : (count: 0, quantity: 0.0);
    final otherStats = await recRepo.pieceStatsByCategory(existing.id!);
    if (!mounted) return false;
    return showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('品类重名，是否合并？'),
        content: Text(
          '「${_nameCtrl.text.trim()}」已存在。合并会把当前品类的记录归到「${existing.name}」下，历史单价保持不变。\n\n'
          '当前品类：${selfStats.count} 条 / ${selfStats.quantity} 件\n'
          '已有品类：${otherStats.count} 条 / ${otherStats.quantity} 件',
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('取消')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('确认合并')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.categoryId == null ? '添加品类' : '编辑品类'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Center(
                  child: GestureDetector(
                    onTap: () => _showImageSourceSheet(),
                    child: Column(
                      children: [
                        Stack(
                          children: [
                            CategoryImage(
                                relativePath: _imagePath, size: 110),
                            // 右上角徽标：查看大图；点图片本身仍是更换图片
                            Positioned(
                              top: 0,
                              right: 0,
                              child: CategoryImagePreviewBadge(
                                  relativePath: _imagePath),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(_imagePath == null ? '添加图片（推荐）' : '更换图片',
                            style: TextStyle(color: Colors.grey.shade700)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _nameCtrl,
                  decoration: const InputDecoration(
                    labelText: '品类名称',
                    hintText: '不填则自动生成，事后可改',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _priceCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                      decimal: true),
                  decoration: const InputDecoration(
                    labelText: '单价（元/件）',
                    prefixText: '¥ ',
                    helperText: '支持 4 位小数，最低 0.0001 元',
                  ),
                ),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: _saving ? null : _save,
                  child: _saving
                      ? const SizedBox(
                          height: 22,
                          width: 22,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : const Text('保存'),
                ),
              ],
            ),
    );
  }

  void _showImageSourceSheet() {
    showModalBottomSheet(
      context: context,
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt),
              title: const Text('拍照'),
              onTap: () {
                Navigator.pop(context);
                _pickImage(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('从相册选择'),
              onTap: () {
                Navigator.pop(context);
                _pickImage(ImageSource.gallery);
              },
            ),
            if (_imagePath != null)
              ListTile(
                leading: const Icon(Icons.delete_outline, color: Colors.red),
                title: const Text('移除图片',
                    style: TextStyle(color: Colors.red)),
                onTap: () {
                  Navigator.pop(context);
                  setState(() => _imagePath = null);
                },
              ),
          ],
        ),
      ),
    );
  }
}
