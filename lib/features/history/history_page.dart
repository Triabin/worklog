import 'dart:io';

import 'package:csv/csv.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/models/company.dart';
import '../../core/models/work_entry.dart';
import '../../core/utils/app_date.dart';
import '../../core/utils/money.dart';
import '../../providers/app_providers.dart';
import '../../providers/data_providers.dart';
import '../../widgets/common_widgets.dart';

class HistoryPage extends ConsumerStatefulWidget {
  const HistoryPage({super.key});

  @override
  ConsumerState<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends ConsumerState<HistoryPage> {
  int? _companyId; // null = 全部
  late DateTime _month; // 当前筛选月份（用 1 号表示）
  WorkEntryType? _type; // null = 全部
  late Future<List<WorkEntry>> _future;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _month = DateTime(now.year, now.month);
    _future = _query();
  }

  List<Company> get _companies =>
      ref.read(companiesProvider).valueOrNull ?? [];

  Future<List<WorkEntry>> _query() {
    return ref.read(recordRepositoryProvider).history(
          companyId: _companyId,
          workDateStart: AppDate.toMs(_month),
          workDateEnd: AppDate.startOfNextMonthMs(_month),
          type: _type,
        );
  }

  void _refresh() => setState(() {
        _future = _query();
      });

  @override
  Widget build(BuildContext context) {
    final companiesAsync = ref.watch(companiesProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('历史数据'),
        actions: [
          IconButton(
            tooltip: '回收站',
            icon: const Icon(Icons.delete_outline),
            onPressed: () async {
              await context.push('/recycle-bin');
              if (mounted) _refresh();
            },
          ),
        ],
      ),
      body: Column(
        children: [
          // 筛选栏
          Container(
            color: Theme.of(context).colorScheme.surface,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                companiesAsync.when(
                  data: (list) => DropdownButton<int?>(
                    value: _companyId,
                    hint: const Text('全部公司'),
                    items: [
                      const DropdownMenuItem(value: null, child: Text('全部公司')),
                      for (final c in list)
                        DropdownMenuItem(value: c.id, child: Text(c.name)),
                    ],
                    onChanged: (v) {
                      setState(() => _companyId = v);
                      _refresh();
                    },
                  ),
                  loading: () => const SizedBox.shrink(),
                  error: (_, __) => const SizedBox.shrink(),
                ),
                ActionChip(
                  avatar: const Icon(Icons.calendar_month, size: 18),
                  label: Text(AppDate.formatMonth(_month)),
                  onPressed: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _month,
                      firstDate: DateTime(2020),
                      lastDate: DateTime.now().add(const Duration(days: 31)),
                    );
                    if (picked != null) {
                      setState(() => _month = DateTime(picked.year, picked.month));
                      _refresh();
                    }
                  },
                ),
                SegmentedButton<WorkEntryType?>(
                  segments: const [
                    ButtonSegment(value: null, label: Text('全部')),
                    ButtonSegment(value: WorkEntryType.piece, label: Text('计件')),
                    ButtonSegment(value: WorkEntryType.time, label: Text('计时')),
                  ],
                  selected: {_type},
                  onSelectionChanged: (s) {
                    setState(() => _type = s.first);
                    _refresh();
                  },
                ),
              ],
            ),
          ),
          Expanded(
            child: FutureBuilder<List<WorkEntry>>(
              future: _future,
              builder: (context, snap) {
                if (snap.connectionState != ConnectionState.done) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snap.hasError) {
                  return Center(child: Text('出错：${snap.error}'));
                }
                final list = snap.data ?? [];
                final companies = <int, Company>{
                  for (final c in _companies) c.id!: c,
                };
                final total =
                    list.fold<int>(0, (s, e) => s + e.amountCents);
                final days = list.map((e) => e.workDate).toSet().length;
                return Column(
                  children: [
                    _SummaryBar(list: list, totalCents: total, days: days),
                    Expanded(
                      child: list.isEmpty
                          ? const Center(child: Text('这个月还没有记录'))
                          : ListView.builder(
                              itemCount: list.length,
                              itemBuilder: (context, i) {
                                final e = list[i];
                                return WorkEntryTile(
                                  entry: e,
                                  companies: companies,
                                  onTap: () => _onEntryTap(e),
                                );
                              },
                            ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _exportCsv,
        icon: const Icon(Icons.ios_share),
        label: const Text('导出 CSV'),
      ),
    );
  }

  Future<void> _onEntryTap(WorkEntry e) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.edit),
              title: const Text('编辑'),
              onTap: () => Navigator.pop(context, 'edit'),
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline, color: Colors.red),
              title: const Text('删除（进回收站）',
                  style: TextStyle(color: Colors.red)),
              onTap: () => Navigator.pop(context, 'delete'),
            ),
          ],
        ),
      ),
    );
    if (action == 'delete') {
      final repo = ref.read(recordRepositoryProvider);
      if (e.type == WorkEntryType.piece) {
        await repo.softDeletePiece(e.id);
      } else {
        await repo.softDeleteTime(e.id);
      }
      invalidateDataProviders(ref);
      _refresh();
    } else if (action == 'edit' && mounted) {
      final saved = await showDialog<bool>(
        context: context,
        builder: (_) => _EditEntryDialog(entry: e),
      );
      if (saved == true) _refresh();
    }
  }

  Future<void> _exportCsv() async {
    final list = await _future;
    final companies = <int, Company>{for (final c in _companies) c.id!: c};
    final rows = <List<dynamic>>[
      ['日期', '类型', '公司', '明细', '数量/工时', '单价(元)', '金额(元)']
    ];
    for (final e in list) {
      final companyName = companies[e.companyId]?.name ?? '';
      if (e.type == WorkEntryType.piece) {
        final r = await ref.read(recordRepositoryProvider).getPiece(e.id);
        rows.add([
          AppDate.formatDate(AppDate.fromMs(e.workDate)),
          '计件',
          companyName,
          e.title,
          r?.quantity ?? '',
          r == null ? '' : Money.format(r.unitPriceCents),
          Money.format(e.amountCents),
        ]);
      } else {
        final r = await ref.read(recordRepositoryProvider).getTime(e.id);
        rows.add([
          AppDate.formatDate(AppDate.fromMs(e.workDate)),
          '计时',
          companyName,
          '计时',
          r?.hoursText ?? '',
          r == null ? '' : Money.format(r.hourlyRateCents),
          Money.format(e.amountCents),
        ]);
      }
    }
    final csv = const ListToCsvConverter().convert(rows);
    final dir = await getTemporaryDirectory();
    final file = File(p.join(
        dir.path,
        '工时记录_${AppDate.formatMonth(_month).replaceAll('年', '-').replaceAll('月', '')}.csv'));
    await file.writeAsString('\uFEFF$csv', encoding: const SystemEncoding());
    await Share.shareXFiles([XFile(file.path)],
        text: '${AppDate.formatMonth(_month)} 工时记录');
  }
}

class _SummaryBar extends StatelessWidget {
  final List<WorkEntry> list;
  final int totalCents;
  final int days;
  const _SummaryBar(
      {required this.list, required this.totalCents, required this.days});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final pieceCount =
        list.where((e) => e.type == WorkEntryType.piece).length;
    final timeCount =
        list.where((e) => e.type == WorkEntryType.time).length;
    final totalMinutes = list
        .where((e) => e.type == WorkEntryType.time)
        .fold<int>(0, (s, e) => s + (e.minutes ?? 0));
    return Container(
      width: double.infinity,
      color: scheme.primaryContainer,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _col('合计', Money.formatWithSymbol(totalCents), bold: true),
          _col('天数', '$days 天'),
          _col('计件', '$pieceCount 笔'),
          _col('计时',
              '${AppDate.formatHours(totalMinutes)}h / $timeCount 笔'),
        ],
      ),
    );
  }

  Widget _col(String label, String value, {bool bold = false}) => Column(
        children: [
          Text(value,
              style: TextStyle(
                  fontSize: 15,
                  fontWeight:
                      bold ? FontWeight.bold : FontWeight.w600)),
          const SizedBox(height: 2),
          Text(label, style: const TextStyle(fontSize: 12)),
        ],
      );
}

/// 编辑条目：计件改数量/日期；计时改工时/日期/单价
class _EditEntryDialog extends ConsumerStatefulWidget {
  final WorkEntry entry;
  const _EditEntryDialog({required this.entry});

  @override
  ConsumerState<_EditEntryDialog> createState() => _EditEntryDialogState();
}

class _EditEntryDialogState extends ConsumerState<_EditEntryDialog> {
  final _ctrl = TextEditingController();
  late DateTime _date;

  @override
  void initState() {
    super.initState();
    _date = AppDate.fromMs(widget.entry.workDate);
    _init();
  }

  Future<void> _init() async {
    final repo = ref.read(recordRepositoryProvider);
    if (widget.entry.type == WorkEntryType.piece) {
      final r = await repo.getPiece(widget.entry.id);
      _ctrl.text = r?.quantity.toString() ?? '';
    } else {
      final r = await repo.getTime(widget.entry.id);
      _ctrl.text = r?.hours.toString() ?? '';
    }
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final repo = ref.read(recordRepositoryProvider);
    final now = DateTime.now().millisecondsSinceEpoch;
    if (widget.entry.type == WorkEntryType.piece) {
      final r = await repo.getPiece(widget.entry.id);
      if (r != null) {
        await repo.updatePiece(r.copyWith(
          quantity: double.tryParse(_ctrl.text.trim()) ?? r.quantity,
          workDate: AppDate.toMs(_date),
          updatedAt: now,
        ));
      }
    } else {
      final r = await repo.getTime(widget.entry.id);
      if (r != null) {
        final hours = double.tryParse(_ctrl.text.trim()) ?? r.hours;
        await repo.updateTime(r.copyWith(
          minutes: (hours * 60).round(),
          workDate: AppDate.toMs(_date),
          updatedAt: now,
        ));
      }
    }
    invalidateDataProviders(ref);
    triggerAutoSync(ref);
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.entry.type == WorkEntryType.piece ? '编辑计件' : '编辑计时'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _ctrl,
            keyboardType:
                const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: widget.entry.type == WorkEntryType.piece
                  ? '数量'
                  : '工时（小时）',
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Text('日期：'),
              TextButton(
                onPressed: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _date,
                    firstDate: DateTime(2020),
                    lastDate: DateTime.now(),
                  );
                  if (picked != null) {
                    setState(() => _date = AppDate.dateOnly(picked));
                  }
                },
                child: Text(AppDate.formatDate(_date)),
              ),
            ],
          ),
        ],
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消')),
        FilledButton(onPressed: _save, child: const Text('保存')),
      ],
    );
  }
}
