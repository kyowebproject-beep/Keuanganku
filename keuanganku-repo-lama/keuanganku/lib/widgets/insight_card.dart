import '../models/category.dart';
import 'package:flutter/material.dart';

import '../core/utils/formatters.dart';
import '../core/utils/period.dart';
import '../database/database_helper.dart';
import '../models/transaction_model.dart';

class InsightCard extends StatelessWidget {
  const InsightCard({super.key, required this.version, required this.hide});
  final int version;
  final bool hide;

  Future<List<String>> _lines() async {
    final db = DatabaseHelper.instance;
    final all = await db.getTransactions();
    final now = DateTime.now();
    final current = Period.current();
    final start = Period.start(current);
    final previous = DateTime(current.year, current.month - 1);
    final day = DateTime.utc(now.year, now.month, now.day)
            .difference(DateTime.utc(start.year, start.month, start.day))
            .inDays + 1;
    final cut = DateTime(Period.start(previous).year, Period.start(previous).month,
        Period.start(previous).day + day);
    var income = 0, expense = 0, before = 0;
    for (final t in all) {
      final out = t.type == TransactionType.expense;
      if (!t.date.isBefore(start) && t.date.isBefore(Period.end(current))) {
        out ? expense += t.amount : income += t.amount;
      } else if (out && !t.date.isBefore(Period.start(previous)) && t.date.isBefore(cut) && t.date.isBefore(start)) {
        before += t.amount;
      }
    }
    final balance = (await db.getSummary()).balance;
    final left = Period.daysLeft();
    final average = expense ~/ day;
    final rest = income > 0 ? income - expense : balance;
    final change = before == 0 ? null : (expense - before) * 100 / before;
    return [
      'Rata-rata pengeluaran per hari: ${rupiah(average)}',
      'Aman dibelanjakan hari ini: ${rupiah(rest > 0 && left > 0 ? rest ~/ left : 0)}',
      'Perkiraan saldo akhir periode: ${rupiah(balance - average * (left > 0 ? left - 1 : 0))}',
      change == null
          ? 'Belum ada data periode lalu untuk dibandingkan'
          : 'Pengeluaran ${change >= 0 ? 'naik' : 'turun'} ${change.abs().toStringAsFixed(0)}% '
              'dibanding periode lalu (sampai hari ke-$day)',
    ];
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<String>>(
        key: ValueKey(version),
        future: _lines(),
        builder: (context, snap) => !snap.hasData || hide
            ? const SizedBox.shrink()
            : Card(
                margin: const EdgeInsets.only(bottom: 16),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [for (final l in snap.data!) Text(l)],
                  ),
                ),
              ),
      );
}
