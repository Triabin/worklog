/// 全局常量
class AppConstants {
  AppConstants._();

  static const appName = '工时记';
  static const appVersion = '1.0.0';
  static const dbFileName = 'worklog.db';
  static const remoteDbFileName = 'worklog.db';
  static const defaultRemoteFolder = 'worklog';

  /// 回收站默认保留天数
  static const defaultRecycleRetentionDays = 30;

  /// 数据库版本
  static const dbVersion = 1;

  /// 计时步进（小时）
  static const hourStep = 0.5;
}
