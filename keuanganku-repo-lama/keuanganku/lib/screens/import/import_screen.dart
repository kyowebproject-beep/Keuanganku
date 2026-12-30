import '../../models/category.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';

import '../../core/utils/formatters.dart';
import '../../core/utils/period.dart';
import '../../database/database_helper.dart';
import '../../models/transaction_model.dart';

/// Pemisah ; atau , dengan dukungan tanda kutip.
List<List<String>> parseCsv(String text) {
  text = text.replaceFirst('\uFEFF', '');
  final first = text.split('\n').first;
  final sep = ';'.allMatches(first).length >= ','.allMatches(first).length ? ';' : ',';
  final rows = <List<String>>[];
  var row = <String>[];
  var cell = StringBuffer();
  var quoted = false;
  for (var i = 0; i < text.length; i++) {
    final c = text[i];
    if (quoted) {
      if (c != '"') {
        cell.write(c);
      } else if (i + 1 < text.length && text[i + 1] == '"') {
        cell.write('"');
        i++;
      } else {
        quoted = false;
      }
    } else if (c == '"') {
      quoted = true;
    } else if (c == sep || c == '\n') {
      row.add(cell.toString().trim());
      cell = StringBuffer();
      if (c == '\n') {
        rows.add(row);
        row = [];
      }
    } else if (c != '\r') {
      cell.write(c);
    }
  }
  row.add(cell.toString().trim());
  rows.add(row);
  return rows.where((r) => r.any((c) => c.isNotEmpty)).toList();
}

/// yyyy-MM-dd atau dd/MM/yyyy. null jika tidak sah.
DateTime? parseDate(String s) {
  final m = RegExp(r'^(\d{1,4})[-/](\d{1,2})[-/](\d{1,4})$').firstMatch(s);
  if (m == null) return null;
  final a = int.parse(m[1]!), b = int.parse(m[2]!), c = int.parse(m[3]!);
  final iso = m[1]!.length == 4;
  final y = iso ? a : c, d = iso ? c : a;
  final date = DateTime(y, b, d);
  return y > 1999 && date.month == b && date.day == d ? date : null;
}

int parseAmount(String s) => int.tryParse(
    s.replaceAll(RegExp(r'[.,]\d{1,2}$'), '').replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;

class ImportScreen extends StatefulWidget {
  const ImportScreen({super.key});

  @override
  State<ImportScreen> createState() => _ImportScreenState();
}

class _ImportScreenState extends State<ImportScreen> {
  static const _fields = ['Tanggal', 'Nominal', 'Catatan', 'Kategori', 'Jenis'];
  List<List<String>> _rows = [];
  final _map = <String, int>{};
  String _status = 'Pilih file CSV dengan baris judul kolom.';
  bool _busy = false;

  Future<void> _pick() async {
    try {
      final file = await openFile();
      if (file == null) return;
      final rows = parseCsv(await file.readAsString());
      if (rows.length < 2) throw const FormatException('File kosong');
      setState(() {
        _rows = rows;
        _map.clear();
        for (final f in _fields) {
          final i = rows.first.indexWhere((h) => h.toLowerCase() == f.toLowerCase());
          if (i >= 0) _map[f] = i;
        }
        _status = '${rows.length - 1} baris. Periksa pemetaan kolom.';
      });
    } catch (e) {
      setState(() => _status = 'Gagal membaca file: $e');
    }
  }

  Future<void> _import() async {
    setState(() => _busy = true);
    try {
      final db = DatabaseHelper.instance;
      final categories = await db.getCategories();
      String key(TransactionModel t) =>
          '${TransactionModel.formatDate(t.date)}|${t.categoryId}|${t.amount}|${t.note ?? ''}';
      final seen = (await db.getTransactions()).map(key).toSet();
      final add = <TransactionModel>[];
      var bad = 0, twice = 0;
      for (final r in _rows.skip(1)) {
        String get(String f) {
          final i = _map[f];
          return i == null || i >= r.length ? '' : r[i].replaceFirst(RegExp(r"^'"), '');
        }

        final date = parseDate(get('Tanggal'));
        final amount = parseAmount(get('Nominal'));
        if (date == null || amount <= 0) {
          bad++;
          continue;
        }
        final kind = get('Jenis').toLowerCase();
        final name = get('Kategori').toLowerCase();
        var type = kind.startsWith('pemasukan') ? TransactionType.income : TransactionType.expense;
        var matches = categories.where((c) => c.name.toLowerCase() == name && (kind.isEmpty || c.type == type));
        if (matches.isEmpty) matches = categories.where((c) => c.name == 'Lainnya' && c.type == type);
        if (matches.isEmpty) matches = categories.where((c) => c.type == type);
        final t = TransactionModel(
            categoryId: matches.first.id!, amount: amount, date: date, note: get('Catatan'));
        if (seen.contains(key(t))) {
          twice++;
        } else {
          add.add(t);
        }
      }
      final raw = await db.database;
      await raw.transaction((txn) async {
        for (final t in add) {
          await txn.insert('transactions', t.toMap());
        }
      });
      if (mounted) {
        setState(() {
          _rows = [];
          _status = '${add.length} diimpor, $twice sudah ada, $bad tidak terbaca.';
        });
      }
    } catch (e) {
      if (mounted) setState(() => _status = 'Gagal mengimpor: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Impor CSV')),
        body: ListView(padding: const EdgeInsets.all(20), children: [
          Text(_status),
          FilledButton.tonal(onPressed: _busy ? null : _pick, child: const Text('Pilih file')),
          if (_rows.isNotEmpty) ...[
            for (final f in _fields)
              DropdownButtonFormField<int>(
                key: ValueKey('$f-${_map[f]}'),
                initialValue: _map[f] ?? -1,
                decoration: InputDecoration(labelText: f),
                items: [
                  const DropdownMenuItem(value: -1, child: Text('(tidak ada)')),
                  for (var i = 0; i < _rows.first.length; i++)
                    DropdownMenuItem(value: i, child: Text(_rows.first[i])),
                ],
                onChanged: (v) => setState(() => v == null || v < 0 ? _map.remove(f) : _map[f] = v),
              ),
            const SizedBox(height: 8),
            Text('Contoh baris pertama: ${_rows[1].join(' | ')}'),
            FilledButton(
                onPressed: _busy || !_map.containsKey('Tanggal') || !_map.containsKey('Nominal') ? null : _import,
                child: const Text('Impor')),
          ],
        ]),
      );
}
