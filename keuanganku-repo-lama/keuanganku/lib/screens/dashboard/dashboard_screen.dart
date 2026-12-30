import '../../core/services/native.dart';
import '../../models/category.dart';
import '../../widgets/app_lock.dart';
import '../../widgets/insight_card.dart';
import '../analytics/analytics_screen.dart';
import '../import/import_screen.dart';
import 'dart:convert';
import 'dart:io';

import '../../core/services/auto_backup.dart';
import '../plans/plans_screen.dart';
import '../../widgets/quick_templates.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/period.dart';
import '../../widgets/confirm.dart';
import '../../core/services/backup_service.dart';
import 'package:flutter/material.dart';

import '../../core/theme/theme_controller.dart';
import '../../core/utils/formatters.dart';
import '../../database/database_helper.dart';
import '../../models/transaction_model.dart';
import '../../widgets/budget_card.dart';
import '../../widgets/end_of_month_banner.dart';
import '../../widgets/transaction_tile.dart';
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
  bool _hide = false;

  Future<void> _menu(String choice) async {
    try {
      if (choice == 'backup') {
        await shareBackup();
      } else if (choice == 'analytics') {
        await _go(const AnalyticsScreen());
      } else if (choice == 'import') {
        await _go(const ImportScreen());
      } else if (choice == 'lock') {
        final result = await configureLock(context);
        await _load();
        if (result != null && mounted) _message(result);
      } else if (choice == 'goals' || choice == 'recurring') {
        await _go(PlansScreen(goals: choice == 'goals'));
      } else if (choice == 'auto') {
        final days = await showDialog<int>(
          context: context,
          builder: (context) => SimpleDialog(
            title: const Text('Cadangan otomatis'),
            children: [
              for (final e in const {0: 'Mati', 1: 'Setiap hari', 7: 'Setiap minggu', 30: 'Setiap 30 hari'}.entries)
                SimpleDialogOption(onPressed: () => Navigator.pop(context, e.key), child: Text(e.value)),
            ],
          ),
        );
        if (days == null) return;
        await _db.setSetting('auto_days', '$days');
        await runAutoBackup();
        if (mounted) _message('Pengaturan tersimpan');
      } else if (choice == 'restore' || choice == 'autorestore') {
        Map<String, dynamic>? data;
        if (choice == 'restore') {
          data = await pickBackup();
        } else {
          final files = await autoBackups();
          if (!mounted) return;
          if (files.isEmpty) return _message('Belum ada cadangan otomatis');
          final file = await showDialog<File>(
            context: context,
            builder: (context) => SimpleDialog(
              title: const Text('Pilih cadangan'),
              children: [
                for (final f in files)
                  SimpleDialogOption(
                      onPressed: () => Navigator.pop(context, f), child: Text(f.uri.pathSegments.last)),
              ],
            ),
          );
          if (file != null) data = jsonDecode(await file.readAsString()) as Map<String, dynamic>;
        }
        if (data == null || !mounted) return;
        if (!await confirm(context,
            'Ganti semua data dengan isi cadangan?', 'Pulihkan')) return;
        await _db.restore(data);
        await ThemeController.load();
        Period.startDay =
            int.tryParse(await _db.getSetting('start_day') ?? '') ?? 25;
        await _load();
        if (mounted) _message('Data dipulihkan');
      } else {
        final day = await showDialog<int>(
          context: context,
          builder: (context) => SimpleDialog(
            title: const Text('Tanggal gajian'),
            children: [
              for (var d = 1; d <= 28; d++)
                SimpleDialogOption(
                  onPressed: () => Navigator.pop(context, d),
                  child: Text('Tanggal $d${d == Period.startDay ? ' ✓' : ''}'),
                ),
            ],
          ),
        );
        if (day == null) return;
        await _db.setSetting('start_day', '$day');
        Period.startDay = day;
        await _load();
      }
    } catch (e) {
      if (mounted) _message('Gagal: $e');
    }
  }

  @override
  void initState() {
    super.initState();
    _listenWidget();
    _load();
  }

  Future<void> _load() async {
    try {
      await _db.runRecurring();
      await runAutoBackup();
    } catch (e) {
      if (mounted) _message('Jadwal atau cadangan otomatis gagal: $e');
    }
    try {
      _hide = await _db.getSetting('hide_balance') == '1';
    } catch (_) {}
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
    await _updateWidget();
  }

  void _message(String text) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(text)));

  Future<void> _go(Widget screen) async {
    final result = await Navigator.push(
        context, MaterialPageRoute(builder: (_) => screen));
    await _load();
    if (result is TransactionModel && mounted) showUndo(context, result, _load);
  }

  Future<void> _openForm([TransactionModel? t]) =>
      _go(AddTransactionScreen(existing: t));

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
      await _load();
      return;
    }
    await _load();
    if (mounted) showUndo(context, t, _load);
  }

  String _greeting() {
    final h = DateTime.now().hour;
    if (h < 11) return 'Selamat pagi';
    if (h < 15) return 'Selamat siang';
    if (h < 18) return 'Selamat sore';
    return 'Selamat malam';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openForm(),
        icon: const Icon(Icons.add),
        label: const Text('Transaksi'),
      ),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 110),
                children: [
                  _header(),
                  const SizedBox(height: 20),
                  _summaryCard(),
                  const SizedBox(height: 20),
                  Row(children: [
                    _action(Icons.account_balance_wallet_outlined, 'Budget',
                        const BudgetScreen()),
                    _action(Icons.history, 'Riwayat', const HistoryScreen()),
                    _action(Icons.pie_chart_outline, 'Laporan',
                        const ReportScreen()),
                    _action(Icons.category_outlined, 'Kategori',
                        const CategoryScreen()),
                  ]),
                  const SizedBox(height: 16),
                  QuickTemplates(version: _version, onChanged: _load),
                  InsightCard(version: _version, hide: _hide),
                  EndOfMonthBanner(key: ValueKey(_version)),
                  BudgetCard(version: _version),
                  Row(children: [
                    Expanded(
                      child: Text('Transaksi terbaru',
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700)),
                    ),
                    TextButton(
                      onPressed: () => _go(const HistoryScreen()),
                      child: const Text('Lihat semua'),
                    ),
                  ]),
                  const SizedBox(height: 4),
                  if (_items.isEmpty) _empty(),
                  ..._items.map(_tile),
                ],
              ),
      ),
    );
  }

  Widget _header() {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_greeting(),
                  style: TextStyle(
                      fontSize: 14, color: scheme.onSurfaceVariant)),
              const Text('Keuanganku',
                  style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.5)),
            ],
          ),
        ),
        IconButton.filledTonal(
          tooltip: dark ? 'Mode terang' : 'Mode gelap',
          onPressed: () => ThemeController.toggle(Theme.of(context).brightness),
          icon: Icon(dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined),
        ),
        PopupMenuButton<String>(
          onSelected: _menu,
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'analytics', child: Text('Analisis')),
            PopupMenuItem(value: 'import', child: Text('Impor CSV')),
            PopupMenuItem(value: 'lock', child: Text('Kunci aplikasi')),
            PopupMenuItem(value: 'day', child: Text('Tanggal gajian')),
            PopupMenuItem(value: 'backup', child: Text('Cadangkan data')),
            PopupMenuItem(value: 'restore', child: Text('Pulihkan data')),
            PopupMenuItem(value: 'auto', child: Text('Cadangan otomatis')),
            PopupMenuItem(value: 'autorestore', child: Text('Pulihkan cadangan otomatis')),
            PopupMenuItem(value: 'recurring', child: Text('Transaksi rutin')),
            PopupMenuItem(value: 'goals', child: Text('Target tabungan')),
          ],
        ),
      ],
    );
  }

  Future<void> _updateWidget() async {
    try {
      final now = DateTime.now();
      final today = TransactionModel.formatDate(now);
      final items = await _db.getTransactions(month: Period.of(now));
      final spent = items
          .where((t) => t.type == TransactionType.expense && TransactionModel.formatDate(t.date) == today)
          .fold(0, (s, t) => s + t.amount);
      // Saat kunci aktif, angka tidak ditampilkan di layar utama
      final hidden = _hide || await hasPin();
      await native.invokeMethod('widget', {
        'balance': hidden ? 'Rp ••••••' : rupiah((await _db.getSummary()).balance),
        'spent': hidden ? 'Rp ••••••' : rupiah(spent),
        'zero': hidden ? 'Rp ••••••' : rupiah(0),
        'date': today,
      });
    } catch (_) {
      // Widget tidak penting untuk jalannya aplikasi
    }
  }

  Future<void> _listenWidget() async {
    native.setMethodCallHandler((call) async {
      if (call.method == 'add' && mounted) await _openForm();
    });
    try {
      if (await native.invokeMethod<bool>('takeAdd') == true && mounted) await _openForm();
    } catch (_) {}
  }

  Future<void> _toggleHide() async {
    setState(() => _hide = !_hide);
    try {
      await _db.setSetting('hide_balance', _hide ? '1' : '0');
    } catch (_) {
      // Pilihan tetap berlaku selama app terbuka
    }
    await _updateWidget();
  }

  Widget _summaryCard() {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: dark
              ? const [Color(0xFF1C2F66), Color(0xFF121C3D)]
              : const [Color(0xFF1E40AF), Color(0xFF172F7A)],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const Text('Total Saldo',
                style: TextStyle(color: Colors.white70, fontSize: 14)),
            IconButton(
              tooltip: _hide ? 'Tampilkan saldo' : 'Sembunyikan saldo',
              onPressed: _toggleHide,
              color: Colors.white,
              iconSize: 20,
              icon: Icon(_hide
                  ? Icons.visibility_off_outlined
                  : Icons.visibility_outlined),
            ),
          ]),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              _hide ? 'Rp ••••••' : rupiah(_summary.balance),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 34,
                fontWeight: FontWeight.w700,
                fontFeatures: tabular,
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(
                child: _pill(
                    Icons.south_west_rounded, 'Pemasukan', _summary.income)),
            const SizedBox(width: 12),
            Expanded(
                child: _pill(
                    Icons.north_east_rounded, 'Pengeluaran', _summary.expense)),
          ]),
        ],
      ),
    );
  }

  Widget _pill(IconData icon, String label, int value) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.2),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 16, color: Colors.white),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      style:
                          const TextStyle(color: Colors.white70, fontSize: 12)),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(_hide ? '••••' : rupiah(value),
                        style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontFeatures: tabular,
                            fontSize: 14)),
                  ),
                ],
              ),
            ),
          ],
        ),
      );

  Widget _action(IconData icon, String label, Widget screen) {
    final scheme = Theme.of(context).colorScheme;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => _go(screen),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Icon(icon, color: scheme.primary),
              ),
              const SizedBox(height: 6),
              Text(label,
                  style: const TextStyle(
                      fontSize: 12, fontWeight: FontWeight.w500)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _empty() {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32),
      child: Column(
        children: [
          Icon(Icons.receipt_long_outlined,
              size: 48, color: scheme.onSurfaceVariant),
          const SizedBox(height: 8),
          Text('Belum ada transaksi',
              style: TextStyle(color: scheme.onSurfaceVariant)),
        ],
      ),
    );
  }

  Widget _tile(TransactionModel t) => Padding(
        key: ValueKey('trx-${t.id}'),
        padding: const EdgeInsets.only(bottom: 10),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: Dismissible(
            key: ValueKey(t.id),
            background: _swipe(Colors.blue, Icons.edit, Alignment.centerLeft),
            secondaryBackground: _swipe(
                expenseColor(context), Icons.delete, Alignment.centerRight),
            confirmDismiss: (direction) async {
              if (direction == DismissDirection.startToEnd) {
                await _openForm(t);
                return false;
              }
              return _confirmDelete();
            },
            onDismissed: (_) => _delete(t),
            child: TransactionTile(item: t, onTap: () => _openForm(t)),
          ),
        ),
      );

  Widget _swipe(Color color, IconData icon, Alignment alignment) => Container(
        color: color,
        alignment: alignment,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Icon(icon, color: Colors.white),
      );
}
