import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/utils/formatters.dart';
import '../../database/database_helper.dart';
import '../../models/category.dart';
import '../../models/transaction_model.dart';
import '../transaction_form/transaction_form_screen.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final _db = DatabaseHelper.instance;
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  int? _categoryId;
  List<CategoryModel> _categories = [];
  List<TransactionModel> _items = [];
  int _request = 0;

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

  void _shift(int delta) {
    _month = DateTime(_month.year, _month.month + delta);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Riwayat')),
      body: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                  onPressed: () => _shift(-1),
                  icon: const Icon(Icons.chevron_left)),
              Text(DateFormat('MMMM yyyy', 'id_ID').format(_month)),
              IconButton(
                  onPressed: () => _shift(1),
                  icon: const Icon(Icons.chevron_right)),
            ],
          ),
          DropdownButton<int?>(
            value: _categoryId,
            items: [
              const DropdownMenuItem(
                  value: null, child: Text('Semua kategori')),
              for (final c in _categories)
                DropdownMenuItem(
                  value: c.id,
                  child: Text(
                      '${c.name} (${c.type == TransactionType.income ? 'masuk' : 'keluar'})'),
                ),
            ],
            onChanged: (id) {
              setState(() => _categoryId = id);
              _load();
            },
          ),
          Expanded(
            child: _items.isEmpty
                ? const Center(child: Text('Tidak ada transaksi'))
                : ListView.builder(
                    itemCount: _items.length,
                    itemBuilder: (context, i) {
                      final t = _items[i];
                      final income = t.type == TransactionType.income;
                      return ListTile(
                        leading: Icon(iconFor(t.categoryIcon),
                            color: Color(t.categoryColor ?? 0xFF757575)),
                        title: Text(t.categoryName ?? '-'),
                        subtitle: Text(
                            '${tanggal(t.date)}  ${t.note ?? ''}'.trim()),
                        trailing: Text(
                          '${income ? '+' : '-'} ${rupiah(t.amount)}',
                          style: TextStyle(
                              color: income ? incomeColor : expenseColor),
                        ),
                        onTap: () async {
                          await Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) =>
                                      AddTransactionScreen(existing: t)));
                          await _load();
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
