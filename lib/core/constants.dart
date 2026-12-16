/// 全局常量
class AppConstants {
  AppConstants._();

  static const appName = '工时记';
  static const appVersion = '1.0.0';
  static const dbFileName = 'worklog.db';
  static const remoteDbFileName = 'worklog.db';
  static const defaultRemoteFolder = 'worklog';

  /// 检查更新的版本清单地址：按顺序尝试，填一个即可。
  /// 可放 Gitee / GitHub / 任意静态托管的 update.json，
  /// 内容示例见项目说明：versionCode / versionName / changelog / apkUrl / force。
  static const updateManifestUrls = <String>[
    'https://gitee.com/triabin/worklog/raw/main/update.json',
    'https://raw.githubusercontent.com/Triabin/worklog/main/update.json',
  ];

  /// 回收站默认保留天数
  static const defaultRecycleRetentionDays = 30;

  /// 数据库版本（v2：计件单价改为万分之一元，支持 4 位小数）
  static const dbVersion = 2;

  /// 计时步进（小时）
  static const hourStep = 0.5;
}
