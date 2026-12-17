import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/models/company.dart';
import '../../core/models/webdav_config.dart';
import '../../core/utils/app_date.dart';
import '../../core/utils/money.dart';
import '../../providers/app_providers.dart';
import '../../providers/data_providers.dart';
import '../../widgets/common_widgets.dart';

class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _autoSync());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // 回到前台、切后台或退出应用时都同步一次；本地有数据时即备份到服务器
    if (state == AppLifecycleState.resumed ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _autoSync();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _autoSync() async {
    final settings = ref.read(settingsRepositoryProvider);
    if (!settings.isWebdavConfigured) return;
    try {
      final result = await ref.read(syncRepositoryProvider).sync();
      // 从服务器恢复了数据：刷新界面，让新数据立即显示
      if (result.direction == SyncDirection.restored && mounted) {
        invalidateDataProviders(ref);
        ref.invalidate(categoriesProvider);
        ref.invalidate(currentCompanyIdProvider);
      }
    } catch (_) {
      // 静默失败，错误已记录到 settings
    }
  }

  @override
  Widget build(BuildContext context) {
    final companiesAsync = ref.watch(companiesProvider);
    final currentId = ref.watch(currentCompanyIdProvider);
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: companiesAsync.when(
          data: (list) =>
              _CompanySwitcher(companies: list, currentId: currentId),
          loading: () => const Text('工时记'),
          error: (_, __) => const Text('工时记'),
        ),
        actions: [
          IconButton(
            tooltip: '历史',
            icon: const Icon(Icons.history),
            onPressed: () => context.push('/history'),
          ),
          IconButton(
            tooltip: '设置',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => context.push('/settings'),
          ),
        ],
      ),
      body: companiesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('出错了：$e')),
        data: (list) {
          if (list.isEmpty) {
            return _EmptyCompany(onCreate: () => context.push('/companies'));
          }
          return RefreshIndicator(
            onRefresh: () async {
              invalidateDataProviders(ref);
              await _autoSync();
            },
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Row(
                  children: [
                    Expanded(
                      child: ref
                          .watch(todayTotalProvider)
                          .when(
                            data: (v) => MoneyCard(
                              title: '今日收入',
                              cents: v,
                              icon: Icons.today,
                            ),
                            loading: () => const MoneyCard(
                              title: '今日收入',
                              cents: 0,
                              icon: Icons.today,
                            ),
                            error: (_, __) => const MoneyCard(
                              title: '今日收入',
                              cents: 0,
                              icon: Icons.today,
                            ),
                          ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ref
                          .watch(monthTotalProvider)
                          .when(
                            data: (v) => MoneyCard(
                              title: '本月已赚',
                              cents: v,
                              icon: Icons.calendar_month,
                            ),
                            loading: () => const MoneyCard(
                              title: '本月已赚',
                              cents: 0,
                              icon: Icons.calendar_month,
                            ),
                            error: (_, __) => const MoneyCard(
                              title: '本月已赚',
                              cents: 0,
                              icon: Icons.calendar_month,
                            ),
                          ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _TodayByCompany(),
                const SizedBox(height: 12),
                _MonthStats(),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: _BigAction(
                        label: '计件',
                        icon: Icons.inventory_2,
                        color: scheme.primary,
                        onTap: () => context.push('/piece'),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: _BigAction(
                        label: '计时',
                        icon: Icons.schedule,
                        color: scheme.secondary,
                        onTap: () => context.push('/time'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      '最近记录',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    TextButton(
                      onPressed: () => context.push('/history'),
                      child: const Text('全部'),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                _RecentList(companies: {for (final c in list) c.id!: c}),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _CompanySwitcher extends StatelessWidget {
  final List<Company> companies;
  final int? currentId;
  const _CompanySwitcher({required this.companies, required this.currentId});

  @override
  Widget build(BuildContext context) {
    final current = companies.where((c) => c.id == currentId).firstOrNull;
    return PopupMenuButton<int?>(
      tooltip: '切换公司',
      offset: const Offset(0, 48),
      itemBuilder: (context) => [
        for (final c in companies)
          PopupMenuItem<int?>(
            value: c.id,
            child: Row(
              children: [
                if (c.id == currentId)
                  const Icon(Icons.check, size: 18)
                else
                  const SizedBox(width: 18),
                const SizedBox(width: 8),
                Expanded(child: Text(c.name)),
              ],
            ),
          ),
        const PopupMenuDivider(),
        const PopupMenuItem<int?>(
          value: -1,
          child: Row(
            children: [
              Icon(Icons.business_outlined, size: 18),
              SizedBox(width: 8),
              Text('管理公司'),
            ],
          ),
        ),
      ],
      onSelected: (value) {
        if (value == -1) {
          context.push('/companies');
        } else {
          // setCurrent is async; read provider via context
          final container = ProviderScope.containerOf(context, listen: false);
          container.read(currentCompanyIdProvider.notifier).setCurrent(value);
        }
      },
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            current?.name ?? '选择公司',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
          ),
          const SizedBox(width: 4),
          const Icon(Icons.arrow_drop_down),
        ],
      ),
    );
  }
}

class _BigAction extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  const _BigAction({
    required this.label,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: SizedBox(
          height: 130,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 44, color: Colors.white),
              const SizedBox(height: 8),
              Text(
                label,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TodayByCompany extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(todayByCompanyProvider);
    final companiesAsync = ref.watch(companiesProvider);
    return async.when(
      loading: () => const SizedBox.shrink(),
      error: (_, __) => const SizedBox.shrink(),
      data: (map) {
        if (map.length <= 1) return const SizedBox.shrink();
        final companies = companiesAsync.valueOrNull ?? [];
        return Card(
          child: ExpansionTile(
            title: const Text('今日各公司收入'),
            children: [
              for (final e in map.entries)
                ListTile(
                  dense: true,
                  title: Text(
                    companies.where((c) => c.id == e.key).firstOrNull?.name ??
                        '公司',
                  ),
                  trailing: Text(
                    Money.formatWithSymbol(e.value),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _MonthStats extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(monthStatProvider);
    return async.when(
      loading: () => const SizedBox(height: 64),
      error: (_, __) => const SizedBox.shrink(),
      data: (s) => Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _stat('本月天数', '${s.workDays}'),
              _stat('本月工时', '${AppDate.formatHours(s.totalMinutes)}h'),
              _stat('本月工资', Money.formatWithSymbol(s.totalCents)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _stat(String label, String value) => Column(
    children: [
      Text(
        value,
        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
      ),
      const SizedBox(height: 2),
      Text(label, style: TextStyle(fontSize: 13, color: Colors.grey.shade600)),
    ],
  );
}

class _RecentList extends ConsumerWidget {
  final Map<int, Company> companies;
  const _RecentList({required this.companies});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(recentProvider);
    return async.when(
      loading: () => const Padding(
        padding: EdgeInsets.all(16),
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (e, _) => Text('出错：$e'),
      data: (list) {
        if (list.isEmpty) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Center(child: Text('还没有记录，点上面按钮开始记一笔吧')),
          );
        }
        return Card(
          child: Column(
            children: [
              for (final e in list)
                WorkEntryTile(entry: e, companies: companies),
            ],
          ),
        );
      },
    );
  }
}

class _EmptyCompany extends StatelessWidget {
  final VoidCallback onCreate;
  const _EmptyCompany({required this.onCreate});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.business, size: 80, color: Colors.grey.shade400),
            const SizedBox(height: 16),
            const Text(
              '还没有公司',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            const Text('先添加一家公司，才能开始记录工时'),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: onCreate,
              icon: const Icon(Icons.add),
              label: const Text('添加公司'),
            ),
          ],
        ),
      ),
    );
  }
}
