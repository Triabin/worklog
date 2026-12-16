import 'dart:convert';

import 'package:flutter/services.dart';

/// 调起系统「保存文件」对话框把内容写到本地，
/// Android 端实现见 android/.../MainActivity.kt，无需存储权限。
class FileSaver {
  FileSaver._();

  static const _channel = MethodChannel('worklog/file_saver');

  /// 保存文本文件；返回是否保存成功（用户取消返回 false）
  static Future<bool> saveText({
    required String fileName,
    required String content,
    String mimeType = 'text/plain',
  }) async {
    final saved = await _channel.invokeMethod<String>('saveFile', {
      'fileName': fileName,
      'mimeType': mimeType,
      'bytes': Uint8List.fromList(utf8.encode(content)),
    });
    return saved != null;
  }
}
