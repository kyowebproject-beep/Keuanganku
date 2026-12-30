import 'dart:convert';

import 'package:flutter/material.dart';

import '../core/utils/formatters.dart';
import '../database/database_helper.dart';
import '../models/category.dart';
import '../models/transaction_model.dart';
import 'confirm.dart';

/// Transaksi sekali tekan. Disimpan di pengaturan, jadi ikut dicadangkan.
class QuickTemplates extends StatefulWidget {
  const QuickTemplates({super.key, required this.version, required this.onChanged});
  final int version;
  final Future<void> Function() onChanged;

  @override
  State<QuickTemplates> createState() => _QuickTemplatesState();
}

class _QuickTemplatesState extends State<QuickTemplates> {
  final _db = DatabaseHelper.instance;
  List<Map<String, dynamic>> _list = [];
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(QuickTemplates old) {
    super.didUpdateWidget(old);
    if (old.version != widget.version) _load();
  }

  Future<void> _load() async {
    final raw = await _db.getSetting('templates');
    if (!mounted) return;
    setState(() => _list = raw == null ? [] : List<Map<String, dynamic>>.from(jsonDecode(raw)));
  }

  Future<void> _store() async {
    await _db.setSetting('templates', jsonEncode(_list));
    if (mounted) setState(() {});
  }

  Future<void> _use(Map<String, dynamic> t) async {
    if (_busy) return;
    _busy = true;
    try {
      final categories = await _db.getCategories();
      if (!categories.any((c) => c.id == t['category_id'])) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: Text('Kategori templat sudah dihapus. Tekan lama untuk menghapus templat.')));
        }
        return;
      }
      final trx = TransactionModel(
          categoryId: t['category_id'] as int,
          amount: t['amount'] as int,
          date: DateTime.now(),
          note: t['name'] as String);
      final id = await _db.insertTransaction(trx);
      await widget.onChanged();
      if (!mounted) return;
      final reload = widget.onChanged;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('${t['name']} dicatat'),
        showCloseIcon: true,
        action: SnackBarAction(
          label: 'Urungkan',
          onPressed: () async {
            await _db.deleteTransaction(id);
            await reload();
          },
        ),
      ));
    } finally {
      _busy = false;
    }
  }

  Future<void> _add() async {
    final categories = await _db.getCategories(type: TransactionType.expense);
    if (!mounted || categories.isEmpty) return;
    final name = TextEditingController(), amount = TextEditingController();
    var category = categories.first.id!;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, set) => AlertDialog(
          title: const Text('Templat baru'),
          scrollable: true,
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: name, maxLength: 30, decoration: const InputDecoration(labelText: 'Nama')),
            TextField(
                controller: amount,
                keyboardType: TextInputType.number,
                inputFormatters: [ThousandsFormatter()],
                decoration: const InputDecoration(labelText: 'Nominal')),
            DropdownButton<int>(
              isExpanded: true,
              value: category,
              items: [for (final c in categories) DropdownMenuItem(value: c.id, child: Text(c.name))],
              onChanged: (v) => set(() => category = v!),
            ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Simpan')),
          ],
        ),
      ),
    );
    final value = int.tryParse(amount.text.replaceAll('.', '')) ?? 0;
    if (ok != true || name.text.trim().isEmpty || value <= 0) return;
    _list.add({'name': name.text.trim(), 'amount': value, 'category_id': category});
    await _store();
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Wrap(spacing: 8, children: [
          for (final t in _list)
            GestureDetector(
              onLongPress: () async {
                if (!await confirm(context, 'Hapus templat ${t['name']}?', 'Hapus')) return;
                _list.remove(t);
                await _store();
              },
              child: ActionChip(
                  label: Text('${t['name']} ${rupiah(t['amount'] as int)}'),
                  onPressed: () => _use(t)),
            ),
          ActionChip(avatar: const Icon(Icons.add, size: 18), label: const Text('Templat'), onPressed: _add),
        ]),
      );
}
