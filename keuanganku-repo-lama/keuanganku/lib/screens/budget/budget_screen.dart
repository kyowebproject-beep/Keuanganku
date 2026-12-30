import '../../core/utils/period.dart';
import 'package:flutter/material.dart';

import '../../core/utils/formatters.dart';
import '../../database/database_helper.dart';
import '../../models/category.dart';

class BudgetScreen extends StatefulWidget {
  const BudgetScreen({super.key});

  @override
  State<BudgetScreen> createState() => _BudgetScreenState();
}

class _BudgetScreenState extends State<BudgetScreen> {
  final _db = DatabaseHelper.instance;
  final _salary = TextEditingController();
  final _percent = <int, TextEditingController>{};
  List<CategoryModel> _categories = [];
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _salary.dispose();
    for (final c in _percent.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final salary = await _db.getSalary();
      final percents = await _db.getBudgetPercents();
      final categories = (await _db.getCategories(type: TransactionType.expense))
          .where((c) => c.parentId == null)
          .toList();
      if (!mounted) return;
      setState(() {
        _categories = categories;
        _salary.text = salary > 0 ? _fmt(salary) : '';
        for (final c in categories) {
          final p = percents[c.id!];
          _percent[c.id!] = TextEditingController(
              text: p == null ? '' : _cleanNumber(p));
        }
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      _message('Gagal memuat: $e');
    }
  }

  String _fmt(int v) =>
      ThousandsFormatter()
          .formatEditUpdate(
              TextEditingValue.empty, TextEditingValue(text: '$v'))
          .text;

  String _cleanNumber(double v) =>
      v == v.roundToDouble() ? '${v.round()}' : v.toString();

  void _message(String text) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(text)));

  int get _salaryValue =>
      int.tryParse(_salary.text.replaceAll('.', '')) ?? 0;

  double _percentOf(int id) =>
      double.tryParse((_percent[id]?.text ?? '').replaceAll(',', '.')) ?? 0;

  double get _totalPercent =>
      _categories.fold(0.0, (sum, c) => sum + _percentOf(c.id!));

  int _amountOf(int id) => (_salaryValue * _percentOf(id) / 100).round();

  Future<void> _fillFromIncome() async {
    final income = await _db.getTotalIncome(month: Period.current());
    if (!mounted) return;
    if (income <= 0) return _message('Belum ada pemasukan bulan ini');
    setState(() => _salary.text = _fmt(income));
  }

  Future<void> _save() async {
    if (_saving) return;
    if (_salaryValue <= 0) return _message('Isi gaji dulu');
    if (_totalPercent > 100.0001) {
      return _message('Total persen melebihi 100%');
    }
    setState(() => _saving = true);
    try {
      await _db.saveBudget(
        salary: _salaryValue,
        percents: {for (final c in _categories) c.id!: _percentOf(c.id!)},
      );
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      _message('Gagal menyimpan: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final total = _totalPercent;
    final remaining = 100 - total;
    final over = remaining < -0.0001;
    final scheme = Theme.of(context).colorScheme;
    final totalText = _cleanNumber(double.parse(total.toStringAsFixed(2)));
    final diffText =
        _cleanNumber(double.parse(remaining.abs().toStringAsFixed(2)));

    return Scaffold(
      appBar: AppBar(title: const Text('Budget Bulanan')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
              children: [
                Text('Gaji / saldo awal bulan',
                    style: Theme.of(context)
                        .textTheme
                        .titleSmall
                        ?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                TextField(
                  controller: _salary,
                  keyboardType: TextInputType.number,
                  inputFormatters: [ThousandsFormatter()],
                  onChanged: (_) => setState(() {}),
                  style: const TextStyle(
                      fontSize: 26, fontWeight: FontWeight.w800),
                  decoration:
                      fieldDecoration(context, prefix: 'Rp ', hint: '0'),
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: _fillFromIncome,
                    icon: const Icon(Icons.download, size: 18),
                    label: const Text('Ambil dari pemasukan bulan ini'),
                  ),
                ),
                const SizedBox(height: 8),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Expanded(
                              child: Text('Dialokasikan',
                                  style:
                                      TextStyle(fontWeight: FontWeight.w600)),
                            ),
                            Text('$totalText%',
                                style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800,
                                    color: over
                                        ? expenseColor(context)
                                        : scheme.primary)),
                          ],
                        ),
                        const SizedBox(height: 10),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: LinearProgressIndicator(
                            value: (total / 100).clamp(0.0, 1.0).toDouble(),
                            minHeight: 10,
                            color: over ? expenseColor(context) : scheme.primary,
                            backgroundColor:
                                (over ? expenseColor(context) : scheme.primary)
                                    .withValues(alpha: 0.15),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          over
                              ? 'Kelebihan $diffText% dari gaji'
                              : 'Belum dialokasikan: $diffText% '
                                  '(${rupiah((_salaryValue * remaining / 100).round())})',
                          style: TextStyle(
                              fontSize: 12,
                              color: over
                                  ? expenseColor(context)
                                  : scheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Text('Pembagian per kategori',
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 10),
                for (final c in _categories) _row(c),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: _saving ? null : _save,
                  child: const Text('Simpan budget'),
                ),
              ],
            ),
    );
  }

  Widget _row(CategoryModel c) {
    final scheme = Theme.of(context).colorScheme;
    final id = c.id!;
    final color = Color(c.color);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: scheme.outlineVariant),
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(iconFor(c.icon), color: color),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(c.name,
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  Text(rupiah(_amountOf(id)),
                      style: TextStyle(
                          fontSize: 12, color: scheme.onSurfaceVariant)),
                ],
              ),
            ),
            SizedBox(
              width: 92,
              child: TextField(
                controller: _percent[id],
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                textAlign: TextAlign.end,
                onChanged: (_) => setState(() {}),
                decoration:
                    fieldDecoration(context, suffix: '%', dense: true),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
