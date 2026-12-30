import '../../widgets/calculator.dart';
import '../../widgets/confirm.dart';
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

  Future<void> _delete() async {
    if (!await confirm(context, 'Hapus transaksi?', 'Hapus')) return;
    try {
      await _db.deleteTransaction(widget.existing!.id!);
      if (mounted) Navigator.pop(context, widget.existing);
    } catch (e) {
      if (mounted) _message('Gagal menghapus: $e');
    }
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
    final scheme = Theme.of(context).colorScheme;
    final accent = _type == TransactionType.income
        ? incomeColor(context)
        : expenseColor(context);
    final visible = _categories.where((c) => c.type == _type).toList();
    CategoryModel? chosen;
    for (final c in visible) {
      if (c.id == _categoryId) chosen = c;
    }
    final root = chosen?.parentId ?? chosen?.id;
    final children = visible.where((c) => c.parentId == root && root != null).toList();
    final labelStyle = Theme.of(context)
        .textTheme
        .titleSmall
        ?.copyWith(fontWeight: FontWeight.w700);

    return Scaffold(
      appBar: AppBar(
          title: Text(widget.existing == null
              ? 'Tambah Transaksi'
              : 'Edit Transaksi'),
          actions: [
            if (widget.existing != null)
              IconButton(
                tooltip: 'Hapus',
                icon: const Icon(Icons.delete_outline),
                onPressed: _delete,
              ),
          ]),
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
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
              const SizedBox(height: 24),
              Text('Nominal', style: labelStyle),
              const SizedBox(height: 8),
              TextFormField(
                controller: _amount,
                keyboardType: TextInputType.number,
                inputFormatters: [ThousandsFormatter()],
                style: TextStyle(
                    fontSize: 30, fontWeight: FontWeight.w800, color: accent),
                decoration: fieldDecoration(
                  context,
                  hint: '0',
                  prefix: 'Rp ',
                  prefixStyle: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                      color: accent),
                ),
                validator: (v) {
                  final n = int.tryParse((v ?? '').replaceAll('.', '')) ?? 0;
                  return n > 0 ? null : 'Nominal harus lebih dari 0';
                },
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  icon: const Icon(Icons.calculate_outlined),
                  label: const Text('Kalkulator'),
                  onPressed: () async {
                    final v = await showCalculator(context, _amount.text.replaceAll('.', ''));
                    if (v != null && mounted) {
                      _amount.text = ThousandsFormatter()
                          .formatEditUpdate(TextEditingValue.empty, TextEditingValue(text: '$v'))
                          .text;
                    }
                  },
                ),
              ),
              const SizedBox(height: 12),
              Text('Kategori', style: labelStyle),
              const SizedBox(height: 8),
              GridView.extent(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                maxCrossAxisExtent: 110,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                children: visible.where((c) => c.parentId == null).map((c) {
                  final selected = c.id == root;
                  final color = Color(c.color);
                  return InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: () => setState(() => _categoryId = c.id),
                    child: Ink(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(18),
                        color: selected
                            ? accent.withValues(alpha: 0.12)
                            : scheme.surfaceContainerLow,
                        border: Border.all(
                            color: selected ? accent : scheme.outlineVariant,
                            width: selected ? 2 : 1),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: color.withValues(alpha: 0.14),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(iconFor(c.icon), color: color),
                          ),
                          const SizedBox(height: 6),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: Text(c.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500)),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
              if (children.isNotEmpty) ...[
                const SizedBox(height: 10),
                Wrap(spacing: 8, children: [
                  for (final c in children)
                    ChoiceChip(
                      avatar: Icon(iconFor(c.icon), size: 16, color: Color(c.color)),
                      label: Text(c.name),
                      selected: c.id == _categoryId,
                      onSelected: (on) => setState(() => _categoryId = on ? c.id : root),
                    ),
                ]),
              ],
              const SizedBox(height: 20),
              Text('Tanggal', style: labelStyle),
              const SizedBox(height: 8),
              Card(
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  leading: Icon(Icons.calendar_today_outlined,
                      color: scheme.primary),
                  title: Text(tanggal(_date)),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _pickDate,
                ),
              ),
              const SizedBox(height: 20),
              TextFormField(
                controller: _note,
                maxLength: 100,
                decoration:
                    fieldDecoration(context, label: 'Catatan (opsional)'),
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
