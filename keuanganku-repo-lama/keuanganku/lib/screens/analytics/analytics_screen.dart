import '../../models/category.dart';
import 'package:flutter/material.dart';

import '../../core/utils/formatters.dart';
import '../../core/utils/period.dart';
import '../../database/database_helper.dart';
import '../../models/transaction_model.dart';
import '../../core/services/pdf_report.dart';

class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({super.key});

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  List<TransactionModel> _all = [];
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  int _year = DateTime.now().year;

  @override
  void initState() {
    super.initState();
    DatabaseHelper.instance.getTransactions().then((v) {
      if (mounted) setState(() => _all = v);
    });
  }

  List<TransactionModel> _between(DateTime a, DateTime b) =>
      _all.where((t) => !t.date.isBefore(a) && t.date.isBefore(b)).toList();

  int _sum(List<TransactionModel> list, TransactionType type) =>
      list.where((t) => t.type == type).fold(0, (s, t) => s + t.amount);

  Widget _bar(int value, int max, Color color) => Row(children: [
        Expanded(child: LinearProgressIndicator(value: value / max, color: color, minHeight: 8)),
        SizedBox(width: 120, child: Text(rupiah(value), textAlign: TextAlign.end, style: const TextStyle(fontSize: 12))),
      ]);

  Widget _rows(List<(String, List<TransactionModel>)> groups) {
    var max = 1;
    for (final g in groups) {
      for (final type in TransactionType.values) {
        final v = _sum(g.$2, type);
        if (v > max) max = v;
      }
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final g in groups) ...[
        const SizedBox(height: 12),
        Text(g.$1),
        _bar(_sum(g.$2, TransactionType.income), max, incomeColor(context)),
        _bar(_sum(g.$2, TransactionType.expense), max, expenseColor(context)),
      ]
    ]);
  }

  Widget _trend() {
    final now = Period.current();
    final months = [for (var i = 5; i >= 0; i--) DateTime(now.year, now.month - i)];
    return ListView(padding: const EdgeInsets.all(16), children: [
      const Text('6 periode terakhir (hijau: masuk, merah: keluar)'),
      _rows([for (final m in months) (Period.label(m), _between(Period.start(m), Period.end(m)))]),
    ]);
  }

  String _short(int v) => v >= 1000000
      ? '${(v / 1000000).toStringAsFixed(1)}jt'
      : v >= 1000 ? '${(v / 1000).round()}rb' : '$v';

  void _showDay(DateTime d, List<TransactionModel> items) => showModalBottomSheet<void>(
        context: context,
        builder: (context) => ListView(padding: const EdgeInsets.all(16), children: [
          Text(tanggal(d), style: const TextStyle(fontWeight: FontWeight.w700)),
          if (items.isEmpty) const Text('Tidak ada transaksi'),
          for (final t in items)
            ListTile(
              title: Text((t.note ?? '').isEmpty ? t.categoryName ?? '-' : t.note!),
              subtitle: Text(t.categoryName ?? '-'),
              trailing: Text('${t.type == TransactionType.income ? '+' : '-'} ${rupiah(t.amount)}'),
            ),
        ]),
      );

  Widget _calendar() {
    final blank = _month.weekday - 1;
    final days = DateTime(_month.year, _month.month + 1, 0).day;
    return ListView(padding: const EdgeInsets.all(8), children: [
      _switcher('${_month.month}/${_month.year}',
          (step) => _month = DateTime(_month.year, _month.month + step)),
      GridView.count(
        crossAxisCount: 7,
        childAspectRatio: 0.7,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        children: [
          for (final h in ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min']) Center(child: Text(h)),
          for (var i = 0; i < blank; i++) const SizedBox(),
          for (var day = 1; day <= days; day++) _cell(DateTime(_month.year, _month.month, day)),
        ],
      ),
    ]);
  }

  Widget _cell(DateTime d) {
    final items = _between(d, DateTime(d.year, d.month, d.day + 1));
    final income = _sum(items, TransactionType.income), expense = _sum(items, TransactionType.expense);
    return InkWell(
      onTap: () => _showDay(d, items),
      child: Column(children: [
        Text('${d.day}'),
        if (income > 0) Text(_short(income), style: TextStyle(fontSize: 10, color: incomeColor(context))),
        if (expense > 0) Text(_short(expense), style: TextStyle(fontSize: 10, color: expenseColor(context))),
      ]),
    );
  }

  Widget _switcher(String label, void Function(int) move) =>
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        IconButton(onPressed: () => setState(() => move(-1)), icon: const Icon(Icons.chevron_left)),
        Text(label),
        IconButton(onPressed: () => setState(() => move(1)), icon: const Icon(Icons.chevron_right)),
      ]);

  Widget _yearly() {
    final items = _between(DateTime(_year), DateTime(_year + 1));
    final month = Period.current();
    final income = _sum(items, TransactionType.income), expense = _sum(items, TransactionType.expense);
    return ListView(padding: const EdgeInsets.all(16), children: [
      _switcher('$_year', (step) => _year += step),
      Text('Masuk ${rupiah(income)}\nKeluar ${rupiah(expense)}\nSelisih ${rupiah(income - expense)}'),
      const SizedBox(height: 12),
      FilledButton(
          onPressed: items.isEmpty ? null : () => sharePdf('Laporan Tahun $_year', 'laporan_$_year', items),
          child: const Text('PDF tahun ini')),
      OutlinedButton(
          onPressed: () => sharePdf('Laporan ${Period.label(month)}',
              'laporan_${TransactionModel.formatDate(month).substring(0, 7)}',
              _between(Period.start(month), Period.end(month))),
          child: const Text('PDF periode berjalan')),
      _rows([
        for (var m = 1; m <= 12; m++)
          ('Bulan $m', _between(DateTime(_year, m), DateTime(_year, m + 1)))
      ]),
    ]);
  }

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 3,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Analisis'),
            bottom: const TabBar(tabs: [Tab(text: 'Tren'), Tab(text: 'Kalender'), Tab(text: 'Tahunan')]),
          ),
          body: TabBarView(children: [_trend(), _calendar(), _yearly()]),
        ),
      );
}
