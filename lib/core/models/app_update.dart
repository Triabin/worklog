/// 版本清单（update.json）解析结果
class AppUpdateInfo {
  final int versionCode;
  final String versionName;
  final String changelog;
  final String apkUrl;
  /// 备用下载地址（主地址失败时回退，例如 Gitee 与 GitHub 互为备份），可为空
  final String apkUrlBackup;
  final bool force; // 强制更新
  final int minVersionCode; // 低于该版本必须更新

  const AppUpdateInfo({
    required this.versionCode,
    required this.versionName,
    required this.changelog,
    required this.apkUrl,
    this.apkUrlBackup = '',
    this.force = false,
    this.minVersionCode = 0,
  });

  factory AppUpdateInfo.fromJson(Map<String, dynamic> json) => AppUpdateInfo(
        versionCode: (json['versionCode'] as num?)?.toInt() ?? 0,
        versionName: json['versionName'] as String? ?? '',
        changelog: json['changelog'] as String? ?? '',
        apkUrl: json['apkUrl'] as String? ?? '',
        apkUrlBackup: json['apkUrlBackup'] as String? ?? '',
        force: json['force'] as bool? ?? false,
        minVersionCode: (json['minVersionCode'] as num?)?.toInt() ?? 0,
      );

  /// 依次尝试的下载地址（主地址 + 备用地址），自动跳过空值
  List<String> get apkUrls => [
        if (apkUrl.isNotEmpty) apkUrl,
        if (apkUrlBackup.isNotEmpty) apkUrlBackup,
      ];

  bool isNewerThan(int currentVersionCode) =>
      versionCode > currentVersionCode && apkUrl.isNotEmpty;

  /// 是否必须更新（高于最小支持版本或显式强制）
  bool requiresForce(int currentVersionCode) =>
      force || (minVersionCode > 0 && currentVersionCode < minVersionCode);
}
