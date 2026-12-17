import 'package:material_ui/material_ui.dart';

import '../core/utils/app_date.dart';

/// 快速日期选择：今天 / 昨天 / 自定义
///
/// 注意：本组件会被用在 isScrollControlled 的底部弹层中。弹层在测量
/// 「固有尺寸」时会给子组件传入无限宽约束，而 Material 按钮
/// （OutlinedButton/FilledButton）在无界宽度下的固有宽度计算会抛
/// `BoxConstraints forces an infinite width`，导致整个弹层布局失败、
/// 渲染为空。因此这里统一使用 Chip 类组件（ChoiceChip/ActionChip），
/// 它们的固有宽度有限，在任何约束下都安全。
class QuickDateSelector extends StatelessWidget {
  final DateTime value;
  final ValueChanged<DateTime> onChanged;
  const QuickDateSelector(
      {super.key, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final today = AppDate.nowDateOnly();
    final yesterday = today.subtract(const Duration(days: 1));
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _chip(context, '今天', AppDate.isSameDay(value, today), () {
          onChanged(today);
        }),
        const SizedBox(width: 8),
        _chip(context, '昨天', AppDate.isSameDay(value, yesterday), () {
          onChanged(yesterday);
        }),
        const SizedBox(width: 8),
        ActionChip(
          avatar: const Icon(Icons.calendar_today, size: 18),
          label: Text(AppDate.formatDate(value)),
          onPressed: () async {
            final picked = await showDatePicker(
              context: context,
              initialDate: value,
              firstDate: DateTime(2020),
              lastDate: today.add(const Duration(days: 1)),
            );
            if (picked != null) onChanged(AppDate.dateOnly(picked));
          },
        ),
      ],
    );
  }

  Widget _chip(
      BuildContext context, String label, bool selected, VoidCallback onTap) {
    final scheme = Theme.of(context).colorScheme;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      selectedColor: scheme.primaryContainer,
      onSelected: (_) => onTap(),
    );
  }
}
