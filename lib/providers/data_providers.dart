import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/models/category.dart';
import '../core/models/company.dart';
import '../core/models/webdav_config.dart';
import '../core/models/work_entry.dart';
import '../data/repositories/record_repository.dart';
import 'app_providers.dart';

/// 所有未删除公司
final companiesProvider = FutureProvider<List<Company>>((ref) {
  return ref.watch(companyRepositoryProvider).all();
});

/// 当前公司（可能为 null，此时引导创建公司）
final currentCompanyProvider = FutureProvider<Company?>((ref) async {
  final id = ref.watch(currentCompanyIdProvider);
  if (id == null) return null;
  final companies = await ref.watch(companiesProvider.future);
  for (final c in companies) {
    if (c.id == id) return c;
  }
  return null;
});

/// 指定公司的品类列表
final categoriesProvider =
    FutureProvider.family<List<Category>, int>((ref, companyId) {
  return ref.watch(categoryRepositoryProvider).byCompany(companyId);
});

/// 今日工资总额（所有公司）
final todayTotalProvider = FutureProvider<int>((ref) {
  ref.watch(currentCompanyIdProvider);
  return ref.watch(recordRepositoryProvider).todayTotalCents();
});

/// 本月工资总额（所有公司）
final monthTotalProvider = FutureProvider<int>((ref) {
  ref.watch(currentCompanyIdProvider);
  return ref.watch(recordRepositoryProvider).monthTotalCents();
});

/// 今日按公司拆分
final todayByCompanyProvider = FutureProvider<Map<int, int>>((ref) {
  ref.watch(currentCompanyIdProvider);
  return ref.watch(recordRepositoryProvider).todayByCompany();
});

/// 最近记录
final recentProvider = FutureProvider<List<WorkEntry>>((ref) {
  ref.watch(currentCompanyIdProvider);
  return ref.watch(recordRepositoryProvider).recent(limit: 8);
});

/// 本月统计（所有公司）
final monthStatProvider = FutureProvider<MonthStat>((ref) {
  ref.watch(currentCompanyIdProvider);
  return ref.watch(recordRepositoryProvider).monthStat();
});

/// 失效所有数据相关 provider（记录变更后调用）
void invalidateDataProviders(WidgetRef ref) {
  ref.invalidate(companiesProvider);
  ref.invalidate(currentCompanyProvider);
  ref.invalidate(todayTotalProvider);
  ref.invalidate(monthTotalProvider);
  ref.invalidate(todayByCompanyProvider);
  ref.invalidate(recentProvider);
  ref.invalidate(monthStatProvider);
}

/// 记录变更后触发自动同步（已配置 WebDAV 时），失败静默
Future<void> triggerAutoSync(WidgetRef ref) async {
  final settings = ref.read(settingsRepositoryProvider);
  if (!settings.isWebdavConfigured) return;
  try {
    final result = await ref.read(syncRepositoryProvider).sync();
    // 同步过程中从服务器恢复了数据：刷新界面
    if (result.direction == SyncDirection.restored) {
      invalidateDataProviders(ref);
      ref.invalidate(categoriesProvider);
      ref.invalidate(currentCompanyIdProvider);
    }
  } catch (_) {}
}
