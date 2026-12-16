/// 版本清单（update.json）解析结果
class AppUpdateInfo {
  final int versionCode;
  final String versionName;
  final String changelog;
  final String apkUrl;
  final bool force; // 强制更新
  final int minVersionCode; // 低于该版本必须更新

  const AppUpdateInfo({
    required this.versionCode,
    required this.versionName,
    required this.changelog,
    required this.apkUrl,
    this.force = false,
    this.minVersionCode = 0,
  });

  factory AppUpdateInfo.fromJson(Map<String, dynamic> json) => AppUpdateInfo(
        versionCode: (json['versionCode'] as num?)?.toInt() ?? 0,
        versionName: json['versionName'] as String? ?? '',
        changelog: json['changelog'] as String? ?? '',
        apkUrl: json['apkUrl'] as String? ?? '',
        force: json['force'] as bool? ?? false,
        minVersionCode: (json['minVersionCode'] as num?)?.toInt() ?? 0,
      );

  bool isNewerThan(int currentVersionCode) =>
      versionCode > currentVersionCode && apkUrl.isNotEmpty;

  /// 是否必须更新（高于最小支持版本或显式强制）
  bool requiresForce(int currentVersionCode) =>
      force || (minVersionCode > 0 && currentVersionCode < minVersionCode);
}
