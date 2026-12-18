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
      final categories = await _db.getCategories(type: TransactionType.expense);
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
    final income = await _db.getTotalIncome(month: DateTime.now());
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

    return Scaffold(
      appBar: AppBar(title: const Text('Budget Bulanan')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                TextField(
                  controller: _salary,
                  keyboardType: TextInputType.number,
                  inputFormatters: [ThousandsFormatter()],
                  onChanged: (_) => setState(() {}),
                  style: const TextStyle(fontSize: 24),
                  decoration: const InputDecoration(
                    labelText: 'Gaji / saldo awal bulan',
                    prefixText: 'Rp ',
                    border: OutlineInputBorder(),
                  ),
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
                Text('Pembagian (% dari gaji)',
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                for (final c in _categories) _row(c),
                const Divider(height: 32),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Total dialokasikan',
                        style: Theme.of(context).textTheme.titleSmall),
                    Text('${_cleanNumber(double.parse(total.toStringAsFixed(2)))}%',
                        style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: over ? expenseColor : null)),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  over
                      ? 'Kelebihan ${_cleanNumber(double.parse((-remaining).toStringAsFixed(2)))}% dari gaji'
                      : 'Belum dialokasikan: ${_cleanNumber(double.parse(remaining.toStringAsFixed(2)))}% '
                          '(${rupiah((_salaryValue * remaining / 100).round())})',
                  style: TextStyle(
                      color: over ? expenseColor : scheme.onSurfaceVariant),
                ),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: _saving ? null : _save,
                  child: const Text('Simpan budget'),
                ),
              ],
            ),
    );
  }

  Widget _row(CategoryModel c) {
    final id = c.id!;
    final color = Color(c.color);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: color.withValues(alpha: 0.15),
            child: Icon(iconFor(c.icon), color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(c.name),
                Text(rupiah(_amountOf(id)),
                    style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
          SizedBox(
            width: 90,
            child: TextField(
              controller: _percent[id],
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              textAlign: TextAlign.end,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                suffixText: '%',
                isDense: true,
                border: OutlineInputBorder(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
