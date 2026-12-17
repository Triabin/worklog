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
class CategoryImage extends StatelessWidget {
  final String? relativePath;
  final double size;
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
          child: Image.file(file, width: size, height: size, fit: BoxFit.cover),
        );
      },
    );
  }

  Widget _placeholder(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(
        Icons.image,
        color: scheme.onSurfaceVariant,
        size: size * 0.5,
      ),
    );
  }
}
