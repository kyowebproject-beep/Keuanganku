import 'package:flutter/material.dart';

import '../../core/utils/formatters.dart';
import '../../database/database_helper.dart';
import '../../models/category.dart';
import '../../models/transaction_model.dart';
import '../../widgets/confirm.dart';

/// Target tabungan (goals = true) atau transaksi rutin.
class PlansScreen extends StatefulWidget {
  const PlansScreen({super.key, required this.goals});
  final bool goals;

  @override
  State<PlansScreen> createState() => _PlansScreenState();
}

class _PlansScreenState extends State<PlansScreen> {
  final _db = DatabaseHelper.instance;
  List<Map<String, dynamic>> _list = [];
  String get _key => widget.goals ? 'goals' : 'recurring';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final list = await _db.getList(_key);
    if (mounted) setState(() => _list = list);
  }

  Future<void> _store() async {
    await _db.setList(_key, _list);
    if (!widget.goals) await _db.runRecurring();
    await _load();
  }

  int _number(String text) => int.tryParse(text.replaceAll('.', '')) ?? 0;

  Widget _money(TextEditingController c, String label) => TextField(
      controller: c,
      keyboardType: TextInputType.number,
      inputFormatters: [ThousandsFormatter()],
      decoration: InputDecoration(labelText: label));

  Future<void> _add() async {
    final categories = widget.goals ? <CategoryModel>[] : await _db.getCategories();
    if (!mounted || (!widget.goals && categories.isEmpty)) return;
    final name = TextEditingController(), amount = TextEditingController();
    var date = DateTime.now();
    var freq = 'Bulanan';
    int? category = categories.isEmpty ? null : categories.first.id;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, set) => AlertDialog(
          title: Text(widget.goals ? 'Target baru' : 'Transaksi rutin baru'),
          scrollable: true,
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: name, maxLength: 40, decoration: const InputDecoration(labelText: 'Nama')),
            _money(amount, widget.goals ? 'Nominal tujuan' : 'Nominal'),
            if (!widget.goals) ...[
              DropdownButton<int>(
                isExpanded: true,
                value: category,
                items: [
                  for (final c in categories)
                    DropdownMenuItem(
                        value: c.id,
                        child: Text('${c.name} (${c.type == TransactionType.income ? 'masuk' : 'keluar'})'))
                ],
                onChanged: (v) => set(() => category = v),
              ),
              DropdownButton<String>(
                isExpanded: true,
                value: freq,
                items: [for (final f in ['Harian', 'Mingguan', 'Bulanan']) DropdownMenuItem(value: f, child: Text(f))],
                onChanged: (v) => set(() => freq = v!),
              ),
            ],
            TextButton.icon(
              icon: const Icon(Icons.event),
              label: Text('${widget.goals ? 'Tenggat' : 'Mulai'}: ${tanggal(date)}'),
              onPressed: () async {
                final d = await showDatePicker(
                    context: context, initialDate: date, firstDate: DateTime.now(), lastDate: DateTime(2100));
                if (d != null) set(() => date = d);
              },
            ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Simpan')),
          ],
        ),
      ),
    );
    final value = _number(amount.text);
    if (ok != true || name.text.trim().isEmpty || value <= 0) return;
    _list.add(widget.goals
        ? {'name': name.text.trim(), 'target': value, 'saved': 0, 'deadline': TransactionModel.formatDate(date)}
        : {'name': name.text.trim(), 'amount': value, 'category_id': category, 'freq': freq,
            'next': TransactionModel.formatDate(date), 'day': date.day});
    await _store();
  }

  Future<void> _fund(Map<String, dynamic> g, int sign) async {
    final amount = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(sign > 0 ? 'Tambah dana' : 'Tarik dana'),
        content: _money(amount, 'Nominal'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Simpan')),
        ],
      ),
    );
    if (ok != true) return;
    final total = (g['saved'] as int) + sign * _number(amount.text);
    g['saved'] = total < 0 ? 0 : total;
    await _store();
  }

  Widget _card(Map<String, dynamic> p) {
    final delete = IconButton(
      icon: const Icon(Icons.delete_outline),
      onPressed: () async {
        if (!await confirm(context, 'Hapus ${p['name']}?', 'Hapus')) return;
        _list.remove(p);
        await _store();
      },
    );
    if (!widget.goals) {
      return Card(
        child: ListTile(
          title: Text('${p['name']} • ${rupiah(p['amount'] as int)}'),
          subtitle: Text('${p['freq']}, berikutnya ${tanggal(DateTime.parse(p['next'] as String))}'),
          trailing: delete,
        ),
      );
    }
    final saved = p['saved'] as int, target = p['target'] as int;
    final deadline = DateTime.parse(p['deadline'] as String);
    final now = DateTime.now();
    var months = (deadline.year - now.year) * 12 + deadline.month - now.month;
    if (months < 1) months = 1;
    final rest = target - saved;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text('${p['name']}', style: const TextStyle(fontWeight: FontWeight.w700))),
            delete,
          ]),
          LinearProgressIndicator(value: (saved / target).clamp(0.0, 1.0), minHeight: 10),
          const SizedBox(height: 8),
          Text('${rupiah(saved)} dari ${rupiah(target)} • tenggat ${tanggal(deadline)}'),
          Text(rest <= 0 ? 'Tercapai!' : 'Sisihkan sekitar ${rupiah((rest / months).ceil())} per bulan'),
          Row(children: [
            TextButton(onPressed: () => _fund(p, 1), child: const Text('Tambah dana')),
            TextButton(onPressed: () => _fund(p, -1), child: const Text('Tarik')),
          ]),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.goals ? 'Target Tabungan' : 'Transaksi Rutin')),
        floatingActionButton: FloatingActionButton(onPressed: _add, child: const Icon(Icons.add)),
        body: _list.isEmpty
            ? const Center(child: Text('Belum ada data'))
            : ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 90), children: [for (final p in _list) _card(p)]),
      );
}
