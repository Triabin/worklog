/// 金额工具：内部统一以整数存储，展示时换算为元。
///
/// - 金额（记录合计、工资）以「分」为单位（1 元 = 100 分）
/// - 计件单价以「万分之一元」为单位（1 元 = 10000 单位，即精确到 1 毫）
class Money {
  Money._();

  /// 1 元 = 100 分（金额单位）
  static const int centsPerYuan = 100;

  /// 1 元 = 10000 单价单位
  static const int unitsPerYuan = 10000;

  /// 1 分 = 100 单价单位
  static const int unitsPerCent = 100;

  // ---- 金额（分） ----

  /// 元 -> 分
  static int fromYuan(num yuan) => (yuan * centsPerYuan).round();

  /// 分 -> 元
  static double toYuan(int cents) => cents / centsPerYuan;

  /// 分 -> 保留 2 位小数的元字符串（不带货币符号）
  static String format(int cents) {
    return (cents / centsPerYuan).toStringAsFixed(2);
  }

  /// 分 -> 带 ¥ 前缀的字符串
  static String formatWithSymbol(int cents) => '¥${format(cents)}';

  /// 把用户输入的字符串解析为分；无法解析返回 null
  static int? tryParseCents(String input) {
    final v = _tryParseYuan(input);
    if (v == null) return null;
    return (v * centsPerYuan).round();
  }

  // ---- 计件单价（万分之一元） ----

  /// 把用户输入的元字符串解析为单价单位；无法解析返回 null
  static int? tryParseUnitPrice(String input) {
    final v = _tryParseYuan(input);
    if (v == null) return null;
    return (v * unitsPerYuan).round();
  }

  /// 单价单位 -> 元字符串：固定至少 2 位小数，多余的小数位按需显示，
  /// 避免 0.5 元显示成 0.5000 元。
  /// 例：5000 -> 0.50；1230 -> 0.123；1234 -> 0.1234；1 -> 0.0001
  static String formatUnitPrice(int units) {
    final fixed = (units / unitsPerYuan).toStringAsFixed(4);
    var end = fixed.length;
    while (end > fixed.indexOf('.') + 3 && fixed[end - 1] == '0') {
      end--;
    }
    return fixed.substring(0, end);
  }

  /// 清洗并解析用户输入的金额（元）；无法解析或为负数返回 null
  static double? _tryParseYuan(String input) {
    final cleaned = input.trim().replaceAll('¥', '').replaceAll(',', '');
    if (cleaned.isEmpty) return null;
    final v = double.tryParse(cleaned);
    if (v == null || v < 0) return null;
    return v;
  }
}
