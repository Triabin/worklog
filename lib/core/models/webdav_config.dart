import '../constants.dart';

class WebdavConfig {
  final String url;
  final String user;
  final String password;
  final String folder;

  const WebdavConfig({
    required this.url,
    required this.user,
    required this.password,
    required this.folder,
  });

  bool get isValid => url.isNotEmpty;

  String get normalizedFolder {
    final f = folder.trim().isEmpty ? AppConstants.defaultRemoteFolder : folder.trim();
    return f.replaceAll(r'\', '/').replaceAll(RegExp(r'^/+'), '');
  }
}

enum SyncDirection { backedUp, restored, skipped }

class SyncResult {
  final SyncDirection direction;
  final String? message;
  final DateTime? remoteMtime;
  final DateTime? localMtime;
  const SyncResult({
    required this.direction,
    this.message,
    this.remoteMtime,
    this.localMtime,
  });
}
