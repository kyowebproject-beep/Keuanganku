import '../../core/utils/period.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../core/services/csv_exporter.dart';
import '../../core/services/excel_export_service.dart';
import '../../core/utils/formatters.dart';
import '../../database/database_helper.dart';
import '../../models/category.dart';
import '../../models/transaction_model.dart';
import '../../widgets/mini_stat.dart';
import '../../widgets/month_switcher.dart';

class ReportScreen extends StatefulWidget {
  const ReportScreen({super.key});

  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  DateTime _month = Period.current();
  List<TransactionModel> _items = [];
  bool _loading = true;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final request = ++_request;
    setState(() => _loading = true);
    try {
      final items =
          await DatabaseHelper.instance.getTransactions(month: _month);
      if (!mounted || request != _request) return;
      setState(() {
        _items = items;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || request != _request) return;
      setState(() {
        _items = [];
        _loading = false;
      });
      _message('Gagal memuat laporan: $e');
    }
  }

  void _message(String text) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(text)));

  void _setMonth(DateTime m) {
    _month = DateTime(m.year, m.month);
    _load();
  }

  Future<void> _export() async {
    try {
      await exportCsv(_items, _month);
    } catch (e) {
      if (mounted) _message('Gagal ekspor: $e');
    }
  }

  Future<void> _exportExcel() async {
    try {
      await ExcelExportService()
          .exportAndShare(year: _month.year, month: _month.month);
    } catch (e) {
      if (mounted) _message('Gagal ekspor: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Laporan'),
        actions: [
          IconButton(
            tooltip: 'Ekspor Excel',
            icon: const Icon(Icons.table_view),
            onPressed: _loading || _items.isEmpty ? null : _exportExcel,
          ),
          IconButton(
            tooltip: 'Ekspor CSV',
            icon: const Icon(Icons.ios_share),
            onPressed: _loading || _items.isEmpty ? null : _export,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          MonthSwitcher(month: _month, onChanged: _setMonth),
          const SizedBox(height: 16),
          if (_loading)
            const Padding(
              padding: EdgeInsets.only(top: 48),
              child: Center(child: CircularProgressIndicator()),
            )
          else
            ..._content(),
        ],
      ),
    );
  }

  List<Widget> _content() {
    final scheme = Theme.of(context).colorScheme;
    var income = 0;
    var expense = 0;
    final totals = <int, int>{};
    final categories = <int, TransactionModel>{};
    for (final t in _items) {
      if (t.type == TransactionType.income) {
        income += t.amount;
      } else {
        expense += t.amount;
        totals[t.categoryId] = (totals[t.categoryId] ?? 0) + t.amount;
        categories[t.categoryId] = t;
      }
    }

    final stats = Row(children: [
      Expanded(
        child: MiniStat(
          label: 'Pemasukan',
          value: rupiah(income),
          color: incomeColor(context),
          icon: Icons.arrow_downward,
        ),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: MiniStat(
          label: 'Pengeluaran',
          value: rupiah(expense),
          color: expenseColor(context),
          icon: Icons.arrow_upward,
        ),
      ),
    ]);

    if (totals.isEmpty) {
      return [
        stats,
        Padding(
          padding: const EdgeInsets.only(top: 48),
          child: Center(
            child: Text('Tidak ada pengeluaran bulan ini',
                style: TextStyle(color: scheme.onSurfaceVariant)),
          ),
        ),
      ];
    }

    final total = totals.values.fold(0, (a, b) => a + b);
    final now = DateTime.now();
    final start = Period.start(_month), end = Period.end(_month);
    int between(DateTime a, DateTime b) => DateTime.utc(b.year, b.month, b.day)
        .difference(DateTime.utc(a.year, a.month, a.day))
        .inDays;
    final days = !now.isBefore(start) && now.isBefore(end)
        ? between(start, now) + 1
        : between(start, end);
    final entries = totals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    Color colorOf(int id) =>
        Color(categories[id]!.categoryColor ?? 0xFF757575);

    return [
      stats,
      const SizedBox(height: 12),
      Text('Rata-rata pengeluaran ${rupiah(total ~/ days)} per hari',
          style: const TextStyle(fontWeight: FontWeight.w600)),
      const SizedBox(height: 16),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: SizedBox(
            height: 230,
            child: Stack(
              alignment: Alignment.center,
              children: [
                PieChart(PieChartData(
                  centerSpaceRadius: 72,
                  sectionsSpace: 3,
                  sections: [
                    for (final e in entries)
                      PieChartSectionData(
                        value: e.value.toDouble(),
                        color: colorOf(e.key),
                        radius: 34,
                        // Irisan kecil tanpa label agar tidak bertumpuk
                        title: e.value / total < 0.08
                            ? ''
                            : '${(e.value / total * 100).toStringAsFixed(0)}%',
                        titleStyle: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.bold),
                      ),
                  ],
                )),
                SizedBox(
                  width: 120,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('Pengeluaran',
                          style: TextStyle(
                              fontSize: 12, color: scheme.onSurfaceVariant)),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(rupiah(total),
                            style: const TextStyle(
                                fontSize: 17, fontWeight: FontWeight.w800)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      const SizedBox(height: 20),
      Text('Rincian kategori',
          style: Theme.of(context)
              .textTheme
              .titleMedium
              ?.copyWith(fontWeight: FontWeight.w700)),
      const SizedBox(height: 10),
      for (final e in entries) _breakdown(categories[e.key]!, e.value, total),
    ];
  }

  Widget _breakdown(TransactionModel t, int value, int total) {
    final scheme = Theme.of(context).colorScheme;
    final color = Color(t.categoryColor ?? 0xFF757575);
    final share = value / total;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: scheme.outlineVariant),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(iconFor(t.categoryIcon), color: color),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(t.categoryName ?? '-',
                            style:
                                const TextStyle(fontWeight: FontWeight.w600)),
                      ),
                      Text(rupiah(value),
                          style:
                              const TextStyle(fontWeight: FontWeight.w700)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: share,
                      minHeight: 6,
                      color: color,
                      backgroundColor: color.withValues(alpha: 0.15),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text('${(share * 100).toStringAsFixed(1)}%',
                      style: TextStyle(
                          fontSize: 12, color: scheme.onSurfaceVariant)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
