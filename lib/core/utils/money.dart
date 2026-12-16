/// 金额工具：内部统一以「分」(int) 存储，展示时换算为元。
class Money {
  Money._();

  /// 元 -> 分
  static int fromYuan(num yuan) => (yuan * 100).round();

  /// 分 -> 元
  static double toYuan(int cents) => cents / 100.0;

  /// 分 -> 保留 2 位小数的元字符串（不带货币符号）
  static String format(int cents) {
    return (cents / 100.0).toStringAsFixed(2);
  }

  /// 分 -> 带 ¥ 前缀的字符串
  static String formatWithSymbol(int cents) => '¥${format(cents)}';

  /// 把用户输入的字符串解析为分；无法解析返回 null
  static int? tryParseCents(String input) {
    final cleaned = input.trim().replaceAll('¥', '').replaceAll(',', '');
    if (cleaned.isEmpty) return null;
    final v = double.tryParse(cleaned);
    if (v == null || v < 0) return null;
    return fromYuan(v);
  }
}
