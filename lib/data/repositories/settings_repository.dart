import 'package:shared_preferences/shared_preferences.dart';

/// 基于 SharedPreferences 的设置存储。
class SettingsRepository {
  SettingsRepository(this._prefs);
  final SharedPreferences _prefs;

  static const _kCurrentCompanyId = 'current_company_id';
  static const _kDefaultCompanyId = 'default_company_id';
  static const _kThemeMode = 'theme_mode';
  static const _kWebdavUrl = 'webdav_url';
  static const _kWebdavUser = 'webdav_user';
  static const _kWebdavPassword = 'webdav_password';
  static const _kWebdavFolder = 'webdav_folder';
  static const _kLastSyncAt = 'last_sync_at';
  static const _kLastSyncError = 'last_sync_error';
  static const _kOnboarded = 'onboarded';

  /// 是否已完成首次启动引导
  bool get onboarded => _prefs.getBool(_kOnboarded) ?? false;
  Future<void> setOnboarded(bool value) => _prefs.setBool(_kOnboarded, value);

  // 公司
  int? get currentCompanyId => _prefs.getInt(_kCurrentCompanyId);
  Future<void> setCurrentCompanyId(int? id) async {
    if (id == null) {
      await _prefs.remove(_kCurrentCompanyId);
    } else {
      await _prefs.setInt(_kCurrentCompanyId, id);
    }
  }

  int? get defaultCompanyId => _prefs.getInt(_kDefaultCompanyId);
  Future<void> setDefaultCompanyId(int? id) async {
    if (id == null) {
      await _prefs.remove(_kDefaultCompanyId);
    } else {
      await _prefs.setInt(_kDefaultCompanyId, id);
    }
  }

  // 主题：0=跟随系统, 1=亮色, 2=暗色
  int get themeMode => _prefs.getInt(_kThemeMode) ?? 0;
  Future<void> setThemeMode(int mode) => _prefs.setInt(_kThemeMode, mode);

  // WebDAV
  String? get webdavUrl => _prefs.getString(_kWebdavUrl);
  String? get webdavUser => _prefs.getString(_kWebdavUser);
  String? get webdavPassword => _prefs.getString(_kWebdavPassword);
  String? get webdavFolder => _prefs.getString(_kWebdavFolder);

  bool get isWebdavConfigured =>
      (webdavUrl ?? '').isNotEmpty;

  Future<void> setWebdav({
    required String url,
    required String user,
    required String password,
    required String folder,
  }) async {
    await _prefs.setString(_kWebdavUrl, url.trim());
    await _prefs.setString(_kWebdavUser, user);
    await _prefs.setString(_kWebdavPassword, password);
    await _prefs.setString(_kWebdavFolder, folder.trim());
  }

  // 同步状态
  int? get lastSyncAt => _prefs.getInt(_kLastSyncAt);
  Future<void> setLastSyncAt(int ms) => _prefs.setInt(_kLastSyncAt, ms);

  String? get lastSyncError => _prefs.getString(_kLastSyncError);
  Future<void> setLastSyncError(String? msg) async {
    if (msg == null) {
      await _prefs.remove(_kLastSyncError);
    } else {
      await _prefs.setString(_kLastSyncError, msg);
    }
  }
}
