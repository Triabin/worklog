import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'data/repositories/settings_repository.dart';
import 'providers/app_providers.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // 初始化中文日期格式化数据，否则 DateFormat('...','zh') 会抛
  // LocaleDataException（首页“最近记录”等用到中文日期的地方会红屏）。
  await initializeDateFormatting('zh_CN', null);
  Intl.defaultLocale = 'zh_CN';
  final sp = await SharedPreferences.getInstance();
  final settings = SettingsRepository(sp);
  runApp(
    ProviderScope(
      overrides: [
        settingsRepositoryProvider.overrideWithValue(settings),
      ],
      child: const WorklogApp(),
    ),
  );
}
