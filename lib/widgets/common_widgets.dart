import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../core/models/company.dart';
import '../core/models/work_entry.dart';
import '../core/utils/app_date.dart';
import '../core/utils/image_storage.dart';
import '../core/utils/money.dart';

/// 大号工资展示卡片
class MoneyCard extends StatelessWidget {
  final String title;
  final int cents;
  final IconData icon;
  final Color? color;
  const MoneyCard({
    super.key,
    required this.title,
    required this.cents,
    required this.icon,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      color: color ?? scheme.surface,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 20, color: scheme.primary),
                const SizedBox(width: 8),
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 15,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            // 固定高度 + 金额过长时等比缩小：保持单行，且左右卡片高度一致
            SizedBox(
              height: 38,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  Money.formatWithSymbol(cents),
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.bold,
                    color: scheme.primary,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 记录列表项
class WorkEntryTile extends StatelessWidget {
  final WorkEntry entry;
  final Map<int, Company>? companies;
  final VoidCallback? onTap;
  final Widget? trailing;
  const WorkEntryTile({
    super.key,
    required this.entry,
    this.companies,
    this.onTap,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isPiece = entry.type == WorkEntryType.piece;
    final companyName = companies?[entry.companyId]?.name ?? '公司';
    return ListTile(
      onTap: onTap,
      leading: CircleAvatar(
        backgroundColor: isPiece
            ? scheme.primaryContainer
            : scheme.secondaryContainer,
        child: Icon(
          isPiece ? Icons.inventory_2 : Icons.schedule,
          color: isPiece
              ? scheme.onPrimaryContainer
              : scheme.onSecondaryContainer,
        ),
      ),
      title: Text(
        entry.title,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      subtitle: Text(
        '$companyName · ${AppDate.formatDateCn(AppDate.fromMs(entry.workDate))}\n${entry.subtitle}',
      ),
      isThreeLine: true,
      trailing:
          trailing ??
          Text(
            Money.formatWithSymbol(entry.amountCents),
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: scheme.primary,
            ),
          ),
    );
  }
}

/// 异步加载品类图片并显示；无图时显示占位
/// [size] 为 null 时铺满父容器（配合 Expanded 使用）
class CategoryImage extends StatelessWidget {
  final String? relativePath;
  final double? size;
  const CategoryImage({super.key, this.relativePath, this.size = 56});

  @override
  Widget build(BuildContext context) {
    if (relativePath == null || relativePath!.isEmpty) {
      return _placeholder(context);
    }
    return FutureBuilder<String>(
      future: ImageStorage.absolute(relativePath),
      builder: (context, snap) {
        if (!snap.hasData || snap.data!.isEmpty) {
          return _placeholder(context);
        }
        final file = File(snap.data!);
        if (!file.existsSync()) return _placeholder(context);
        return ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: _fill(Image.file(file, fit: BoxFit.cover)),
        );
      },
    );
  }

  /// size 为 null 时铺满父容器，否则固定为正方形
  Widget _fill(Widget child) {
    if (size == null) return SizedBox.expand(child: child);
    return SizedBox(width: size, height: size, child: child);
  }

  Widget _placeholder(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return _fill(Container(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(
        Icons.image,
        color: scheme.onSurfaceVariant,
        size: size == null ? 32 : size! * 0.5,
      ),
    ));
  }
}

/// 叠在图片右上角的预览按钮：只有点到这个小徽标才全屏预览，
/// 避免"点图即预览"在记件时造成的误触
class CategoryImagePreviewBadge extends StatelessWidget {
  final String? relativePath;
  const CategoryImagePreviewBadge({super.key, required this.relativePath});

  @override
  Widget build(BuildContext context) {
    if (relativePath == null || relativePath!.isEmpty) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.all(4),
      child: Material(
        color: Colors.black54,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: () => showCategoryImagePreview(context, relativePath),
          child: const Padding(
            padding: EdgeInsets.all(3),
            child: Icon(Icons.zoom_out_map, size: 14, color: Colors.white),
          ),
        ),
      ),
    );
  }
}

/// 全屏预览品类图片：黑底、可双指缩放，点击任意位置关闭
Future<void> showCategoryImagePreview(
    BuildContext context, String? relativePath) async {
  if (relativePath == null || relativePath.isEmpty) return;
  final abs = await ImageStorage.absolute(relativePath);
  final file = File(abs);
  if (!context.mounted || !file.existsSync()) return;
  await showDialog<void>(
    context: context,
    barrierColor: Colors.black,
    builder: (ctx) => GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => Navigator.pop(ctx),
      child: InteractiveViewer(
        maxScale: 5,
        child: Center(child: Image.file(file, fit: BoxFit.contain)),
      ),
    ),
  );
}
