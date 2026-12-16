import 'package:intl/intl.dart';

/// 日期工具（与 intl 的 DateUtils 区分，命名为 AppDate）。
class AppDate {
  AppDate._();

  /// 去掉时分秒，返回本地当天 00:00
  static DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  static DateTime nowDateOnly() => dateOnly(DateTime.now());

  /// 日期 -> 毫秒时间戳（当天 00:00）
  static int toMs(DateTime d) => dateOnly(d).millisecondsSinceEpoch;

  static DateTime fromMs(int ms) =>
      DateTime.fromMillisecondsSinceEpoch(ms, isUtc: false);

  static bool isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  static bool isSameMonth(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month;

  /// 当月 1 号 00:00 的毫秒
  static int startOfMonthMs([DateTime? ref]) {
    final d = ref ?? DateTime.now();
    return DateTime(d.year, d.month, 1).millisecondsSinceEpoch;
  }

  /// 下月 1 号 00:00 的毫秒（用于 < 比较）
  static int startOfNextMonthMs([DateTime? ref]) {
    final d = ref ?? DateTime.now();
    if (d.month == 12) {
      return DateTime(d.year + 1, 1, 1).millisecondsSinceEpoch;
    }
    return DateTime(d.year, d.month + 1, 1).millisecondsSinceEpoch;
  }

  static String formatDate(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

  static String formatDateCn(DateTime d) =>
      DateFormat('M月d日', 'zh').format(d);

  static String formatDateTime(DateTime d) =>
      DateFormat('yyyy-MM-dd HH:mm').format(d);

  static String formatMonth(DateTime d) => DateFormat('yyyy年M月').format(d);

  /// 小时分钟转成 "x.5" 形式的小时字符串
  static String formatHours(int minutes) {
    final h = minutes / 60.0;
    if (h == h.roundToDouble()) {
      return h.toInt().toString();
    }
    return h.toStringAsFixed(1);
  }
}
