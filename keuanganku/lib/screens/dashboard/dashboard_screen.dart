import 'package:flutter/material.dart';

import '../../core/utils/formatters.dart';
import '../../database/database_helper.dart';
import '../../models/category.dart';
import '../../models/transaction_model.dart';
import '../../widgets/budget_card.dart';
import '../../widgets/end_of_month_banner.dart';
import '../budget/budget_screen.dart';
import '../category/category_screen.dart';
import '../history/history_screen.dart';
import '../report/report_screen.dart';
import '../transaction_form/transaction_form_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final _db = DatabaseHelper.instance;
  Summary _summary = const Summary(income: 0, expense: 0);
  List<TransactionModel> _items = [];
  bool _loading = true;
  int _version = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final summary = await _db.getSummary();
      final items = await _db.getTransactions(limit: 20);
      if (!mounted) return;
      setState(() {
        _summary = summary;
        _items = items;
        _loading = false;
        _version++;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      _message('Gagal memuat data: $e');
    }
  }

  void _message(String text) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(text)));

  Future<void> _openForm([TransactionModel? t]) async {
    await Navigator.push(context,
        MaterialPageRoute(builder: (_) => AddTransactionScreen(existing: t)));
    await _load();
  }

  Future<bool> _confirmDelete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus transaksi?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Batal')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Hapus')),
        ],
      ),
    );
    return ok ?? false;
  }

  Future<void> _delete(TransactionModel t) async {
    // Hapus dari daftar dulu, syarat dari Dismissible
    setState(() => _items.removeWhere((x) => x.id == t.id));
    try {
      await _db.deleteTransaction(t.id!);
    } catch (e) {
      if (mounted) _message('Gagal menghapus: $e');
    }
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Keuanganku'),
        actions: [
          _nav(Icons.account_balance_wallet, 'Budget', const BudgetScreen()),
          _nav(Icons.history, 'Riwayat', const HistoryScreen()),
          _nav(Icons.pie_chart, 'Laporan', const ReportScreen()),
          _nav(Icons.category, 'Kategori', const CategoryScreen()),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _openForm,
        child: const Icon(Icons.add),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
              children: [
                const EndOfMonthBanner(),
                _summaryCard(),
                BudgetCard(version: _version),
                const SizedBox(height: 16),
                Text('Transaksi terbaru',
                    style: Theme.of(context).textTheme.titleMedium),
                if (_items.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(32),
                    child: Center(child: Text('Belum ada transaksi')),
                  ),
                ..._items.map(_tile),
              ],
            ),
    );
  }

  Widget _nav(IconData icon, String label, Widget screen) => IconButton(
        tooltip: label,
        icon: Icon(icon),
        onPressed: () async {
          await Navigator.push(
              context, MaterialPageRoute(builder: (_) => screen));
          await _load();
        },
      );

  Widget _summaryCard() => Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Total Saldo'),
              Text(rupiah(_summary.balance),
                  style: Theme.of(context).textTheme.headlineMedium),
              const Divider(height: 24),
              Row(children: [
                _total('Pemasukan', _summary.income, incomeColor),
                _total('Pengeluaran', _summary.expense, expenseColor),
              ]),
            ],
          ),
        ),
      );

  Widget _total(String label, int value, Color color) => Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label),
            Text(rupiah(value),
                style: TextStyle(color: color, fontWeight: FontWeight.bold)),
          ],
        ),
      );

  Widget _tile(TransactionModel t) {
    final income = t.type == TransactionType.income;
    final note = t.note ?? '';
    final color = Color(t.categoryColor ?? 0xFF757575);
    return Dismissible(
      key: ValueKey(t.id),
      background: _swipe(Colors.blue, Icons.edit, Alignment.centerLeft),
      secondaryBackground:
          _swipe(expenseColor, Icons.delete, Alignment.centerRight),
      confirmDismiss: (direction) async {
        if (direction == DismissDirection.startToEnd) {
          await _openForm(t);
          return false;
        }
        return _confirmDelete();
      },
      onDismissed: (_) => _delete(t),
      child: ListTile(
        contentPadding: EdgeInsets.zero,
        onTap: () => _openForm(t),
        leading: CircleAvatar(
          backgroundColor: color.withValues(alpha: 0.15),
          child: Icon(iconFor(t.categoryIcon), color: color),
        ),
        title: Text(note.isEmpty ? t.categoryName ?? '-' : note,
            maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text('${t.categoryName} • ${tanggal(t.date)}'),
        trailing: Text(
          '${income ? '+' : '-'} ${rupiah(t.amount)}',
          style: TextStyle(
              color: income ? incomeColor : expenseColor,
              fontWeight: FontWeight.bold),
        ),
      ),
    );
  }

  Widget _swipe(Color color, IconData icon, Alignment alignment) => Container(
        color: color,
        alignment: alignment,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Icon(icon, color: Colors.white),
      );
}
