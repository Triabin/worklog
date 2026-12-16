import 'dart:convert';
import 'dart:io';

import '../../core/constants.dart';
import '../../core/models/app_update.dart';

/// 检查更新：拉取版本清单（update.json），与当前版本比较。
/// 清单可放在 Gitee / GitHub / 任意静态托管，地址在 AppConstants.updateManifestUrls 配置。
class UpdateRepository {
  /// 返回可用的新版本；已是最新返回 null；网络/配置异常抛出 Exception。
  Future<AppUpdateInfo?> check({required int currentVersionCode}) async {
    final urls = AppConstants.updateManifestUrls;
    if (urls.isEmpty) {
      throw Exception('尚未配置更新清单地址（AppConstants.updateManifestUrls）');
    }
    Object? lastError;
    for (final url in urls) {
      try {
        final json = await _fetchJson(url);
        final info = AppUpdateInfo.fromJson(json);
        return info.isNewerThan(currentVersionCode) ? info : null;
      } catch (e) {
        lastError = e;
      }
    }
    throw Exception('检查更新失败：$lastError');
  }

  Future<Map<String, dynamic>> _fetchJson(String url) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
    try {
      final request = await client.getUrl(Uri.parse(url));
      request.headers.set(HttpHeaders.cacheControlHeader, 'no-cache');
      final response = await request.close();
      if (response.statusCode != 200) {
        throw Exception('HTTP ${response.statusCode}');
      }
      final body = await response.transform(utf8.decoder).join();
      final data = jsonDecode(body);
      if (data is! Map<String, dynamic>) {
        throw Exception('版本清单格式不正确');
      }
      return data;
    } finally {
      client.close(force: true);
    }
  }
}
