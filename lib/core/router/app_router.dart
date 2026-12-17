import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../features/companies/companies_page.dart';
import '../../features/companies/company_detail_page.dart';
import '../../features/history/history_page.dart';
import '../../features/history/recycle_bin_page.dart';
import '../../features/home/home_page.dart';
import '../../features/onboarding/welcome_page.dart';
import '../../features/piece/category_page.dart';
import '../../features/piece/piece_page.dart';
import '../../features/settings/settings_page.dart';
import '../../features/settings/webdav_config_page.dart';
import '../../features/time/time_page.dart';

class AppRouter {
  AppRouter._();

  static GoRouter build({String initialLocation = '/'}) => GoRouter(
        initialLocation: initialLocation,
        routes: [
          GoRoute(path: '/welcome', builder: (_, __) => const WelcomePage()),
          GoRoute(path: '/', builder: (_, __) => const HomePage()),
          GoRoute(path: '/piece', builder: (_, __) => const PiecePage()),
          GoRoute(
            path: '/piece/category',
            builder: (_, state) {
              final id = state.uri.queryParameters['id'];
              final cid = state.uri.queryParameters['companyId'];
              return CategoryPage(
                categoryId: id == null ? null : int.tryParse(id),
                companyId: cid == null ? null : int.tryParse(cid),
              );
            },
          ),
          GoRoute(path: '/time', builder: (_, __) => const TimePage()),
          GoRoute(
            path: '/companies',
            builder: (_, __) => const CompaniesPage(),
          ),
          GoRoute(
            path: '/companies/detail',
            builder: (_, state) {
              final id = state.uri.queryParameters['id'];
              return CompanyDetailPage(
                companyId: id == null ? null : int.tryParse(id),
              );
            },
          ),
          GoRoute(path: '/history', builder: (_, __) => const HistoryPage()),
          GoRoute(
              path: '/recycle-bin', builder: (_, __) => const RecycleBinPage()),
          GoRoute(path: '/settings', builder: (_, __) => const SettingsPage()),
          GoRoute(
            path: '/settings/webdav',
            builder: (_, state) => WebdavConfigPage(
              restoreAfterConfigure:
                  state.uri.queryParameters['restore'] == '1',
            ),
          ),
        ],
        errorBuilder: (context, state) => Scaffold(
          appBar: AppBar(title: const Text('页面未找到')),
          body: Center(child: Text('错误：${state.error}')),
        ),
      );
}
