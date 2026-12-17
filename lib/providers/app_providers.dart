import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/repositories/category_repository.dart';
import '../data/repositories/company_repository.dart';
import '../data/repositories/record_repository.dart';
import '../data/repositories/settings_repository.dart';
import '../data/repositories/sync_repository.dart';
import '../data/repositories/update_repository.dart';

/// 在 main 中用已初始化好的实例 override
final settingsRepositoryProvider = Provider<SettingsRepository>(
  (ref) => throw UnimplementedError('settingsRepositoryProvider not overridden'),
);

final companyRepositoryProvider = Provider((ref) => CompanyRepository());
final categoryRepositoryProvider = Provider((ref) => CategoryRepository());
final recordRepositoryProvider = Provider((ref) => RecordRepository());
final syncRepositoryProvider =
    Provider((ref) => SyncRepository(ref.watch(settingsRepositoryProvider)));
final updateRepositoryProvider = Provider((ref) => UpdateRepository());

// ---- 当前公司 ----

class CurrentCompanyIdNotifier extends Notifier<int?> {
  @override
  int? build() {
    final settings = ref.watch(settingsRepositoryProvider);
    final current = settings.currentCompanyId;
    if (current != null) return current;
    return settings.defaultCompanyId;
  }

  Future<void> setCurrent(int? id) async {
    final settings = ref.read(settingsRepositoryProvider);
    await settings.setCurrentCompanyId(id);
    state = id;
  }

  Future<void> setDefault(int? id) async {
    final settings = ref.read(settingsRepositoryProvider);
    await settings.setDefaultCompanyId(id);
    state = id; // 设为默认时也作为当前
  }
}

final currentCompanyIdProvider =
    NotifierProvider<CurrentCompanyIdNotifier, int?>(
        CurrentCompanyIdNotifier.new);

// ---- 主题 ----

class ThemeModeNotifier extends Notifier<ThemeMode> {
  @override
  ThemeMode build() {
    final settings = ref.watch(settingsRepositoryProvider);
    switch (settings.themeMode) {
      case 1:
        return ThemeMode.light;
      case 2:
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }

  Future<void> set(ThemeMode mode) async {
    final settings = ref.read(settingsRepositoryProvider);
    await settings.setThemeMode(mode.index);
    state = mode;
  }
}

final themeModeProvider =
    NotifierProvider<ThemeModeNotifier, ThemeMode>(ThemeModeNotifier.new);
