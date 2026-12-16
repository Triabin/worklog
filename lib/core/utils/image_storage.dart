import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// 品类图片存储：保存到 App 文档目录，数据库只存相对路径。
class ImageStorage {
  ImageStorage._();
  static const folder = 'category_images';

  /// 保存图片，返回相对路径（如 category_images/xxx.jpg）
  static Future<String> save(XFile file) async {
    final dir = await getApplicationDocumentsDirectory();
    final imgDir = Directory(p.join(dir.path, folder));
    if (!await imgDir.exists()) {
      await imgDir.create(recursive: true);
    }
    final name = '${DateTime.now().microsecondsSinceEpoch}.jpg';
    final target = p.join(imgDir.path, name);
    await File(file.path).copy(target);
    return p.join(folder, name);
  }

  /// 相对路径 -> 绝对路径（用于 Image.file）
  static Future<String> absolute(String? relative) async {
    final dir = await getApplicationDocumentsDirectory();
    if (relative == null || relative.isEmpty) return '';
    return p.join(dir.path, relative);
  }
}
