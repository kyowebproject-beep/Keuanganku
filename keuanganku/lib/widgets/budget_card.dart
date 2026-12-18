import 'package:flutter/material.dart';

import '../core/utils/formatters.dart';
import '../database/database_helper.dart';
import '../models/category.dart';
import '../screens/budget/budget_screen.dart';

/// Kartu progres budget bulan ini. Ubah [version] untuk memuat ulang data.
class BudgetCard extends StatefulWidget {
  const BudgetCard({super.key, this.version = 0});
  final int version;

  @override
  State<BudgetCard> createState() => _BudgetCardState();
}

class _BudgetCardState extends State<BudgetCard> {
  final _db = DatabaseHelper.instance;
  int _salary = 0;
  Map<int, double> _percents = {};
  Map<int, int> _spent = {};
  List<CategoryModel> _categories = [];
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant BudgetCard old) {
    super.didUpdateWidget(old);
    if (old.version != widget.version) _load();
  }

  Future<void> _load() async {
    final request = ++_request;
    try {
      final salary = await _db.getSalary();
      final percents = await _db.getBudgetPercents();
      final spent = await _db.getExpenseByCategory(DateTime.now());
      final categories = await _db.getCategories(type: TransactionType.expense);
      if (!mounted || request != _request) return;
      setState(() {
        _salary = salary;
        _percents = percents;
        _spent = spent;
        _categories = categories;
      });
    } catch (_) {
      // Kartu budget bersifat tambahan, kegagalan tidak perlu mengganggu dashboard
    }
  }

  Future<void> _open() async {
    await Navigator.push(
        context, MaterialPageRoute(builder: (_) => const BudgetScreen()));
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final items = _categories.where((c) => _percents.containsKey(c.id)).toList();

    if (_salary <= 0 || items.isEmpty) {
      return Card(
        child: ListTile(
          leading: const Icon(Icons.account_balance_wallet),
          title: const Text('Atur budget bulanan'),
          subtitle: const Text('Bagi gaji ke tabungan, kebutuhan, jajan, dll'),
          trailing: const Icon(Icons.chevron_right),
          onTap: _open,
        ),
      );
    }

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: _open,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text('Budget bulan ini',
                        style: Theme.of(context).textTheme.titleMedium),
                  ),
                  const Icon(Icons.edit_outlined, size: 18),
                ],
              ),
              const SizedBox(height: 12),
              for (final c in items) _bar(c),
            ],
          ),
        ),
      ),
    );
  }

  Widget _bar(CategoryModel c) {
    final budget = (_salary * _percents[c.id!]! / 100).round();
    final spent = _spent[c.id!] ?? 0;
    final ratio = budget <= 0 ? 0.0 : spent / budget;
    final color = ratio > 1
        ? expenseColor
        : ratio >= 0.8
            ? Colors.orange
            : Color(c.color);
    final left = budget - spent;

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(iconFor(c.icon), size: 18, color: color),
              const SizedBox(width: 8),
              Expanded(child: Text(c.name)),
              Text('${rupiah(spent)} / ${rupiah(budget)}',
                  style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: ratio.clamp(0.0, 1.0).toDouble(),
              minHeight: 8,
              color: color,
              backgroundColor: color.withValues(alpha: 0.15),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            left >= 0
                ? 'Sisa ${rupiah(left)}'
                : 'Lewat ${rupiah(-left)}',
            style: TextStyle(
                fontSize: 12,
                color: left >= 0 ? null : expenseColor),
          ),
        ],
      ),
    );
  }
}
