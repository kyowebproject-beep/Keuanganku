import '../core/utils/period.dart';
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
      final spent = await _db.getExpenseByCategory(Period.current());
      final categories = (await _db.getCategories(type: TransactionType.expense))
          .where((c) => c.parentId == null)
          .toList();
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
    final scheme = Theme.of(context).colorScheme;
    final items = _categories.where((c) => _percents.containsKey(c.id)).toList();

    if (_salary <= 0 || items.isEmpty) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Card(
          clipBehavior: Clip.antiAlias,
          child: ListTile(
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            leading: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: scheme.primary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(Icons.account_balance_wallet_outlined,
                  color: scheme.primary),
            ),
            title: const Text('Atur budget bulanan',
                style: TextStyle(fontWeight: FontWeight.w600)),
            subtitle: const Text('Bagi gaji ke tiap kategori pengeluaran'),
            trailing: const Icon(Icons.chevron_right),
            onTap: _open,
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: _open,
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text('Budget periode ini',
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700)),
                    ),
                    Icon(Icons.tune, size: 20, color: scheme.onSurfaceVariant),
                  ],
                ),
                const SizedBox(height: 14),
                for (final c in items) _bar(c),
                Text(_daily(items),
                    style: const TextStyle(fontWeight: FontWeight.w600)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _daily(List<CategoryModel> items) {
    var left = 0;
    for (final c in items) {
      left += (_salary * _percents[c.id!]! / 100).round() - (_spent[c.id!] ?? 0);
    }
    final days = Period.daysLeft();
    return left <= 0
        ? 'Budget periode ini sudah habis'
        : 'Aman belanja ${rupiah(left ~/ days)} per hari ($days hari lagi)';
  }

  Widget _bar(CategoryModel c) {
    final scheme = Theme.of(context).colorScheme;
    final budget = (_salary * _percents[c.id!]! / 100).round();
    final spent = _spent[c.id!] ?? 0;
    final ratio = budget <= 0 ? 0.0 : spent / budget;
    final color = ratio > 1
        ? expenseColor(context)
        : ratio >= 0.8
            ? Colors.orange
            : Color(c.color);
    final left = budget - spent;

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(iconFor(c.icon), size: 18, color: color),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(c.name,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
              ),
              Text(
                left >= 0 ? 'Sisa ${rupiah(left)}' : 'Lewat ${rupiah(-left)}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: left >= 0 ? scheme.onSurfaceVariant : color,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: ratio.clamp(0.0, 1.0).toDouble(),
              minHeight: 8,
              color: color,
              backgroundColor: color.withValues(alpha: 0.15),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '${rupiah(spent)} dari ${rupiah(budget)}  •  ${(ratio * 100).round()}%',
            style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}
