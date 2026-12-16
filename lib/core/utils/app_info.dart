import 'package:flutter/services.dart';

/// 本机应用信息与系统安装器调用（Android 端实现见 MainActivity.kt）。
class AppInfo {
  AppInfo._();

  static const _channel = MethodChannel('worklog/app_info');

  /// 已安装应用的版本号与版本名（来自 Android 包信息）
  static Future<({int versionCode, String versionName})> version() async {
    final map = await _channel.invokeMapMethod<String, dynamic>('getVersion');
    return (
      versionCode: (map?['versionCode'] as num?)?.toInt() ?? 0,
      versionName: map?['versionName'] as String? ?? '',
    );
  }

  /// 拉起系统安装器安装 APK；
  /// 返回 false 表示用户尚未允许本应用「安装未知应用」。
  static Future<bool> installApk(String path) async {
    final ok = await _channel.invokeMethod<bool>('installApk', {'path': path});
    return ok ?? false;
  }
}
