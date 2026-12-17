import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants.dart';
import '../../core/models/company.dart';
import '../../core/models/time_record.dart';
import '../../core/utils/app_date.dart';
import '../../core/utils/money.dart';
import '../../providers/app_providers.dart';
import '../../providers/data_providers.dart';
import '../../widgets/date_selector.dart';

class TimePage extends ConsumerStatefulWidget {
  const TimePage({super.key});

  @override
  ConsumerState<TimePage> createState() => _TimePageState();
}

class _TimePageState extends ConsumerState<TimePage> {
  late final TextEditingController _hoursCtrl;
  late final TextEditingController _rateCtrl;
  DateTime _date = AppDate.nowDateOnly();
  bool _saving = false;
  bool _ratePrefilled = false;

  @override
  void initState() {
    super.initState();
    _hoursCtrl = TextEditingController(text: '8');
    _rateCtrl = TextEditingController();
  }

  /// 字段留空时回退到公司默认工时单价（保证合计与保存都不会变成 0）。
  int _effectiveRateCents(Company? company) =>
      _rateCents > 0 ? _rateCents : (company?.defaultHourlyRateCents ?? 0);

  @override
  void dispose() {
    _hoursCtrl.dispose();
    _rateCtrl.dispose();
    super.dispose();
  }

  double get _hours => double.tryParse(_hoursCtrl.text.trim()) ?? 0;
  int get _rateCents => Money.tryParseCents(_rateCtrl.text) ?? 0;

  void _changeHours(double delta) {
    final next = (_hours + delta).clamp(0, 24);
    _hoursCtrl.text = next == next.roundToDouble()
        ? next.toInt().toString()
        : next.toStringAsFixed(1);
    setState(() {});
  }

  Future<void> _save() async {
    final company = ref.read(currentCompanyProvider).valueOrNull;
    if (company == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('请先选择公司')));
      return;
    }
    final hours = _hours;
    if (hours <= 0) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('工时要大于 0')));
      return;
    }
    final rateCents = _effectiveRateCents(company);
    if (rateCents < 0) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('单价不正确')));
      return;
    }
    setState(() => _saving = true);
    final now = DateTime.now().millisecondsSinceEpoch;
    final record = TimeRecord(
      companyId: company.id!,
      minutes: (hours * 60).round(),
      hourlyRateCents: rateCents,
      workDate: AppDate.toMs(_date),
      createdAt: now,
      updatedAt: now,
    );
    await ref.read(recordRepositoryProvider).insertTime(record);
    invalidateDataProviders(ref);
    triggerAutoSync(ref);
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('已记录')));
      context.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final company = ref.watch(currentCompanyProvider).valueOrNull;
    // 公司数据异步加载完成后，把默认单价可靠地预填进字段（仅一次）。
    ref.listen(currentCompanyProvider, (prev, next) {
      final c = next.valueOrNull;
      if (c != null && !_ratePrefilled && _rateCtrl.text.isEmpty) {
        _ratePrefilled = true;
        _rateCtrl.text = Money.format(c.defaultHourlyRateCents);
        if (mounted) setState(() {});
      }
    });
    final amount = (_effectiveRateCents(company) * _hours).round();
    return Scaffold(
      appBar: AppBar(title: const Text('计时')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('工时（小时）',
                      style: TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      IconButton.filled(
                        onPressed: () =>
                            _changeHours(-AppConstants.hourStep),
                        icon: const Icon(Icons.remove),
                        iconSize: 28,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: _hoursCtrl,
                          keyboardType:
                              const TextInputType.numberWithOptions(
                                  decimal: true),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                              fontSize: 32, fontWeight: FontWeight.bold),
                          decoration: const InputDecoration(
                              hintText: '小时', suffixText: '小时'),
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                      const SizedBox(width: 12),
                      IconButton.filled(
                        onPressed: () =>
                            _changeHours(AppConstants.hourStep),
                        icon: const Icon(Icons.add),
                        iconSize: 28,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [2, 4, 6, 8, 10, 12]
                        .map((h) => ActionChip(
                              label: Text('${h}h'),
                              onPressed: () {
                                _hoursCtrl.text = h.toString();
                                setState(() {});
                              },
                            ))
                        .toList(),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('工时单价（元/小时）',
                      style: TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _rateCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                        decimal: true),
                    style: const TextStyle(
                        fontSize: 22, fontWeight: FontWeight.w600),
                    decoration: const InputDecoration(
                      prefixText: '¥ ',
                      hintText: '默认取公司设置',
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('日期',
                      style: TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  QuickDateSelector(value: _date, onChanged: (d) {
                    setState(() => _date = d);
                  }),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('合计工资',
                      style: TextStyle(fontSize: 18)),
                  Text(Money.formatWithSymbol(amount),
                      style: const TextStyle(
                          fontSize: 26, fontWeight: FontWeight.bold)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: _saving
                ? const SizedBox(
                    height: 22,
                    width: 22,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('保存'),
          ),
        ],
      ),
    );
  }
}
