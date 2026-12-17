import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/company.dart';
import '../../core/models/work_entry.dart';
import '../../providers/app_providers.dart';
import '../../providers/data_providers.dart';
import '../../widgets/common_widgets.dart';

class RecycleBinPage extends ConsumerStatefulWidget {
  const RecycleBinPage({super.key});

  @override
  ConsumerState<RecycleBinPage> createState() => _RecycleBinPageState();
}

class _RecycleBinPageState extends ConsumerState<RecycleBinPage> {
  late Future<List<WorkEntry>> _future;

  @override
  void initState() {
    super.initState();
    _future = ref.read(recordRepositoryProvider).recycleBin();
  }

  void _refresh() => setState(() {
        _future = ref.read(recordRepositoryProvider).recycleBin();
      });

  @override
  Widget build(BuildContext context) {
    final companiesAsync = ref.watch(companiesProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('回收站'),
        actions: [
          TextButton(
            onPressed: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (_) => AlertDialog(
                  title: const Text('清空回收站'),
                  content: const Text('彻底删除后无法恢复，确定吗？'),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: const Text('取消')),
                    FilledButton(
                        onPressed: () => Navigator.pop(context, true),
                        child: const Text('清空')),
                  ],
                ),
              );
              if (ok == true) {
                await ref
                    .read(recordRepositoryProvider)
                    .purgeExpired(retentionDays: 0);
                invalidateDataProviders(ref);
                triggerAutoSync(ref);
                _refresh();
              }
            },
            child: const Text('清空'),
          ),
        ],
      ),
      body: companiesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('出错：$e')),
        data: (companies) {
          final map = <int, Company>{for (final c in companies) c.id!: c};
          return FutureBuilder<List<WorkEntry>>(
            future: _future,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              final list = snap.data ?? [];
              if (list.isEmpty) {
                return const Center(child: Text('回收站是空的'));
              }
              return ListView.builder(
                itemCount: list.length,
                itemBuilder: (context, i) {
                  final e = list[i];
                  return WorkEntryTile(
                    entry: e,
                    companies: map,
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: '恢复',
                          icon: const Icon(Icons.restore),
                          onPressed: () async {
                            final repo = ref.read(recordRepositoryProvider);
                            if (e.type == WorkEntryType.piece) {
                              await repo.restorePiece(e.id);
                            } else {
                              await repo.restoreTime(e.id);
                            }
                            invalidateDataProviders(ref);
                            triggerAutoSync(ref);
                            _refresh();
                          },
                        ),
                        IconButton(
                          tooltip: '彻底删除',
                          icon:
                              const Icon(Icons.delete_forever, color: Colors.red),
                          onPressed: () async {
                            final ok = await showDialog<bool>(
                              context: context,
                              builder: (_) => AlertDialog(
                                title: const Text('彻底删除'),
                                content: const Text('删除后无法恢复，确定吗？'),
                                actions: [
                                  TextButton(
                                      onPressed: () =>
                                          Navigator.pop(context, false),
                                      child: const Text('取消')),
                                  FilledButton(
                                      onPressed: () =>
                                          Navigator.pop(context, true),
                                      child: const Text('删除')),
                                ],
                              ),
                            );
                            if (ok == true) {
                              final repo =
                                  ref.read(recordRepositoryProvider);
                              if (e.type == WorkEntryType.piece) {
                                await repo.purgePiece(e.id);
                              } else {
                                await repo.purgeTime(e.id);
                              }
                              invalidateDataProviders(ref);
                              triggerAutoSync(ref);
                              _refresh();
                            }
                          },
                        ),
                      ],
                    ),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}
