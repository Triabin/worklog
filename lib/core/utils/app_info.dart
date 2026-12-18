import 'package:flutter/services.dart';

/// 本机应用信息与系统安装器调用（Android 端实现见 MainActivity.kt）。
class AppInfo {
  AppInfo._();

  static const _channel = MethodChannel('worklog/app_info');

  /// 已安装应用的版本信息（来自 Android 包信息）
  ///
  /// 分架构包的 versionCode 会被 Flutter 叠加 ABI 偏移（v7a +1000、arm64 +2000、
  /// x86_64 +4000，见 android/app/build.gradle.kts 注释），而 update.json 里的
  /// versionCode 用的是 pubspec.yaml 的 `+N`，所以比较版本要用 [buildNumber]
  /// （去掉 ABI 偏移后的构建号），不要直接用 [versionCode]。
  static Future<({int versionCode, int buildNumber, String versionName})>
      version() async {
    final map = await _channel.invokeMapMethod<String, dynamic>('getVersion');
    final code = (map?['versionCode'] as num?)?.toInt() ?? 0;
    return (
      versionCode: code,
      buildNumber: code % 1000,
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
