import '../../core/utils/period.dart';
import '../../widgets/confirm.dart';
import 'package:flutter/material.dart';

import '../../core/utils/formatters.dart';
import '../../database/database_helper.dart';
import '../../models/category.dart';
import '../../models/transaction_model.dart';
import '../../widgets/mini_stat.dart';
import '../../widgets/month_switcher.dart';
import '../../widgets/transaction_tile.dart';
import '../transaction_form/transaction_form_screen.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final _db = DatabaseHelper.instance;
  DateTime _month = Period.current();
  int? _categoryId;
  List<CategoryModel> _categories = [];
  List<TransactionModel> _items = [];
  int _request = 0;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final request = ++_request;
    final categories = await _db.getCategories();
    final items =
        await _db.getTransactions(month: _month, categoryId: _categoryId);
    if (!mounted || request != _request) return;
    setState(() {
      _categories = categories;
      _items = items;
    });
  }

  void _setMonth(DateTime m) {
    setState(() => _month = DateTime(m.year, m.month));
    _load();
  }

  void _setCategory(int? id) {
    setState(() => _categoryId = id);
    _load();
  }

  Widget _chip(String label, int? id) => Padding(
        padding: const EdgeInsets.only(right: 8),
        child: ChoiceChip(
          label: Text(label),
          selected: _categoryId == id,
          showCheckmark: false,
          onSelected: (_) => _setCategory(id),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final q = _query.trim().toLowerCase();
    final shown = _items
        .where((t) => '${t.note ?? ''} ${t.categoryName ?? ''} ${t.amount} ${rupiah(t.amount)}'
            .toLowerCase()
            .contains(q))
        .toList();
    var income = 0;
    var expense = 0;
    for (final t in shown) {
      if (t.type == TransactionType.income) {
        income += t.amount;
      } else {
        expense += t.amount;
      }
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Riwayat')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
            child: MonthSwitcher(month: _month, onChanged: _setMonth),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
            child: TextField(
              onChanged: (v) => setState(() => _query = v),
              decoration: fieldDecoration(context,
                  hint: 'Cari catatan, kategori, nominal', dense: true),
            ),
          ),
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              children: [
                _chip('Semua', null),
                for (final c in _categories)
                  _chip(
                      c.type == TransactionType.income
                          ? '${c.name} · masuk'
                          : c.name,
                      c.id),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
            child: Row(children: [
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
            ]),
          ),
          Expanded(
            child: shown.isEmpty
                ? Center(
                    child: Text('Tidak ada transaksi',
                        style: TextStyle(
                            color:
                                Theme.of(context).colorScheme.onSurfaceVariant)))
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                    itemCount: shown.length,
                    itemBuilder: (context, i) {
                      final t = shown[i];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: TransactionTile(
                          item: t,
                          onTap: () async {
                            final result = await Navigator.push(
                                context,
                                MaterialPageRoute(
                                    builder: (_) =>
                                        AddTransactionScreen(existing: t)));
                            await _load();
                            if (result is TransactionModel && context.mounted) {
                              showUndo(this.context, result, _load);
                            }
                          },
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
