import 'package:flutter/material.dart';

import '../../core/utils/formatters.dart';
import '../../database/database_helper.dart';
import '../../models/category.dart';

class CategoryScreen extends StatefulWidget {
  const CategoryScreen({super.key});

  @override
  State<CategoryScreen> createState() => _CategoryScreenState();
}

class _CategoryScreenState extends State<CategoryScreen> {
  final _db = DatabaseHelper.instance;
  List<CategoryModel> _items = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final items = await _db.getCategories();
    if (mounted) setState(() => _items = items);
  }

  void _message(String text) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(text)));

  Future<void> _edit([CategoryModel? old]) async {
    var name = old?.name ?? '';
    var type = old?.type ?? TransactionType.expense;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialog) => AlertDialog(
          title: Text(old == null ? 'Kategori baru' : 'Ubah kategori'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                initialValue: name,
                maxLength: 20,
                decoration: const InputDecoration(labelText: 'Nama'),
                onChanged: (v) => name = v,
              ),
              if (old == null)
                DropdownButton<TransactionType>(
                  value: type,
                  items: const [
                    DropdownMenuItem(
                        value: TransactionType.expense,
                        child: Text('Pengeluaran')),
                    DropdownMenuItem(
                        value: TransactionType.income,
                        child: Text('Pemasukan')),
                  ],
                  onChanged: (v) => setDialog(() => type = v!),
                ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Batal')),
            FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Simpan')),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;
    if (name.trim().isEmpty) return _message('Nama tidak boleh kosong');
    final category = CategoryModel(
      id: old?.id,
      name: name.trim(),
      type: type,
      icon: old?.icon ?? 'other',
      color: old?.color ?? 0xFF00695C,
    );
    try {
      old == null
          ? await _db.insertCategory(category)
          : await _db.updateCategory(category);
      await _load();
    } catch (_) {
      if (mounted) _message('Nama kategori sudah ada');
    }
  }

  Future<void> _delete(CategoryModel c) async {
    final deleted = await _db.deleteCategory(c.id!);
    if (!mounted) return;
    if (!deleted) return _message('Kategori masih dipakai transaksi');
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Kategori')),
      floatingActionButton: FloatingActionButton(
          onPressed: _edit, child: const Icon(Icons.add)),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 88),
        children: [
          for (final c in _items)
            ListTile(
              leading: Icon(iconFor(c.icon), color: Color(c.color)),
              title: Text(c.name),
              subtitle: Text(c.type == TransactionType.income
                  ? 'Pemasukan'
                  : 'Pengeluaran'),
              onTap: () => _edit(c),
              trailing: IconButton(
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => _delete(c)),
            ),
        ],
      ),
    );
  }
}
