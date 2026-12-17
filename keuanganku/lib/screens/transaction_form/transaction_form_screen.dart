import 'package:flutter/material.dart';

import '../../core/utils/formatters.dart';
import '../../database/database_helper.dart';
import '../../models/category.dart';
import '../../models/transaction_model.dart';

class AddTransactionScreen extends StatefulWidget {
  const AddTransactionScreen({super.key, this.existing});
  final TransactionModel? existing;

  @override
  State<AddTransactionScreen> createState() => _AddTransactionScreenState();
}

class _AddTransactionScreenState extends State<AddTransactionScreen> {
  final _db = DatabaseHelper.instance;
  final _formKey = GlobalKey<FormState>();
  final _amount = TextEditingController();
  final _note = TextEditingController();

  TransactionType _type = TransactionType.expense;
  DateTime _date = DateTime.now();
  int? _categoryId;
  List<CategoryModel> _categories = [];
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final t = widget.existing;
    if (t != null) {
      _type = t.type ?? _type;
      _date = t.date;
      _categoryId = t.categoryId;
      _note.text = t.note ?? '';
      _amount.text = ThousandsFormatter()
          .formatEditUpdate(TextEditingValue.empty,
              TextEditingValue(text: '${t.amount}'))
          .text;
    }
    _loadCategories();
  }

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _loadCategories() async {
    final list = await _db.getCategories();
    if (mounted) setState(() => _categories = list);
  }

  void _message(String text) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(text)));

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null && mounted) setState(() => _date = picked);
  }

  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    final categoryId = _categoryId;
    if (categoryId == null) return _message('Pilih kategori dulu');
    setState(() => _saving = true);
    final t = TransactionModel(
      id: widget.existing?.id,
      categoryId: categoryId,
      amount: int.parse(_amount.text.replaceAll('.', '')),
      date: _date,
      note: _note.text.trim(),
    );
    try {
      widget.existing == null
          ? await _db.insertTransaction(t)
          : await _db.updateTransaction(t);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      _message('Gagal menyimpan: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent =
        _type == TransactionType.income ? incomeColor : expenseColor;
    final visible = _categories.where((c) => c.type == _type).toList();
    return Scaffold(
      appBar: AppBar(
          title: Text(widget.existing == null
              ? 'Tambah Transaksi'
              : 'Edit Transaksi')),
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SegmentedButton<TransactionType>(
                segments: const [
                  ButtonSegment(
                      value: TransactionType.expense,
                      label: Text('Pengeluaran')),
                  ButtonSegment(
                      value: TransactionType.income,
                      label: Text('Pemasukan')),
                ],
                selected: {_type},
                onSelectionChanged: (s) => setState(() {
                  _type = s.first;
                  _categoryId = null;
                }),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _amount,
                keyboardType: TextInputType.number,
                inputFormatters: [ThousandsFormatter()],
                style: TextStyle(fontSize: 28, color: accent),
                decoration: const InputDecoration(
                    labelText: 'Nominal',
                    prefixText: 'Rp ',
                    border: OutlineInputBorder()),
                validator: (v) {
                  final n = int.tryParse((v ?? '').replaceAll('.', '')) ?? 0;
                  return n > 0 ? null : 'Nominal harus lebih dari 0';
                },
              ),
              const SizedBox(height: 16),
              GridView.extent(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                maxCrossAxisExtent: 110,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                children: visible.map((c) {
                  final selected = c.id == _categoryId;
                  return InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => setState(() => _categoryId = c.id),
                    child: Ink(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        color: selected
                            ? accent.withValues(alpha: 0.12)
                            : null,
                        border: Border.all(
                            color: selected ? accent : Colors.black12,
                            width: selected ? 2 : 1),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(iconFor(c.icon), color: Color(c.color)),
                          const SizedBox(height: 4),
                          Text(c.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12)),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.calendar_today),
                title: Text(tanggal(_date)),
                trailing: const Icon(Icons.chevron_right),
                onTap: _pickDate,
              ),
              TextFormField(
                controller: _note,
                maxLength: 100,
                decoration: const InputDecoration(
                    labelText: 'Catatan (opsional)',
                    border: OutlineInputBorder()),
              ),
              const SizedBox(height: 8),
              FilledButton(
                onPressed: _saving ? null : _save,
                child: const Text('Simpan'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
