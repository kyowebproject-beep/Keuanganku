import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/services/csv_exporter.dart';
import '../../core/services/excel_export_service.dart';
import '../../core/utils/formatters.dart';
import '../../database/database_helper.dart';
import '../../models/category.dart';
import '../../models/transaction_model.dart';

class ReportScreen extends StatefulWidget {
  const ReportScreen({super.key});

  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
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

  void _select(int year, int month) {
    _month = DateTime(year, month);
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
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              DropdownButton<int>(
                value: _month.month,
                items: [
                  for (var m = 1; m <= 12; m++)
                    DropdownMenuItem(
                        value: m,
                        child: Text(DateFormat.MMMM('id_ID')
                            .format(DateTime(2000, m)))),
                ],
                onChanged: (m) => _select(_month.year, m!),
              ),
              const SizedBox(width: 24),
              DropdownButton<int>(
                value: _month.year,
                items: [
                  for (var y = 2000; y <= 2100; y++)
                    DropdownMenuItem(value: y, child: Text('$y')),
                ],
                onChanged: (y) => _select(y!, _month.month),
              ),
            ],
          ),
          const SizedBox(height: 24),
          if (_loading)
            const Center(child: CircularProgressIndicator())
          else
            ..._chart(),
        ],
      ),
    );
  }

  List<Widget> _chart() {
    final totals = <int, int>{};
    final categories = <int, TransactionModel>{};
    for (final t in _items.where((t) => t.type == TransactionType.expense)) {
      totals[t.categoryId] = (totals[t.categoryId] ?? 0) + t.amount;
      categories[t.categoryId] = t;
    }
    if (totals.isEmpty) {
      return const [Center(child: Text('Tidak ada pengeluaran bulan ini'))];
    }
    final total = totals.values.fold(0, (a, b) => a + b);
    final entries = totals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    Color colorOf(int id) =>
        Color(categories[id]!.categoryColor ?? 0xFF757575);

    return [
      SizedBox(
        height: 240,
        child: PieChart(PieChartData(
          centerSpaceRadius: 40,
          sectionsSpace: 2,
          sections: [
            for (final e in entries)
              PieChartSectionData(
                value: e.value.toDouble(),
                color: colorOf(e.key),
                radius: 70,
                // Irisan kecil tanpa label agar tidak bertumpuk
                title: e.value / total < 0.05
                    ? ''
                    : '${(e.value / total * 100).toStringAsFixed(0)}%',
                titleStyle: const TextStyle(
                    color: Colors.white, fontWeight: FontWeight.bold),
              ),
          ],
        )),
      ),
      const SizedBox(height: 16),
      Text('Total pengeluaran: ${rupiah(total)}',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleMedium),
      for (final e in entries)
        ListTile(
          leading: Icon(iconFor(categories[e.key]!.categoryIcon),
              color: colorOf(e.key)),
          title: Text(categories[e.key]!.categoryName ?? '-'),
          subtitle: Text('${(e.value / total * 100).toStringAsFixed(1)}%'),
          trailing: Text(rupiah(e.value)),
        ),
    ];
  }
}
