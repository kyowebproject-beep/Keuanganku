import 'dart:convert';
import '../../core/utils/period.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import '../models/category.dart';
import '../models/transaction_model.dart';

class Summary {
  final int income;
  final int expense;
  const Summary({required this.income, required this.expense});
  int get balance => income - expense;
}

class DatabaseHelper {
  DatabaseHelper._();
  static final DatabaseHelper instance = DatabaseHelper._();

  Future<Database>? _db;
  Future<Database> get database => _db ??= _open();

  Future<Database> _open() async {
    return openDatabase(
      join(await getDatabasesPath(), 'keuangan.db'),
      version: 4,
      onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  // Kategori bawaan: [nama, tipe, ikon, warna]
  static const _defaultCategories = [
    ['Gaji', 'income', 'work', 0xFF2E7D32],
    ['Bonus', 'income', 'gift', 0xFF43A047],
    ['Lainnya', 'income', 'more', 0xFF66BB6A],
    ['Makan', 'expense', 'food', 0xFFE53935],
    ['Transportasi', 'expense', 'transport', 0xFFFB8C00],
    ['Tagihan', 'expense', 'bill', 0xFF8E24AA],
    ['Belanja', 'expense', 'shopping', 0xFFD81B60],
    ['Lainnya', 'expense', 'more', 0xFF757575],
  ];

  Future<void> _seed(DatabaseExecutor db, List<List<Object>> list) async {
    final batch = db.batch();
    for (final c in list) {
      batch.insert(
        'categories',
        {'name': c[0], 'type': c[1], 'icon': c[2], 'color': c[3]},
        // UNIQUE (name, type): kategori yang sudah ada dilewati
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }
    await batch.commit(noResult: true);
  }

  Future<void> _createBudgetTables(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS budgets (
        category_id INTEGER PRIMARY KEY
                    REFERENCES categories(id) ON DELETE CASCADE,
        percent     REAL NOT NULL CHECK (percent > 0)
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS settings (
        key   TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE categories (
        id    INTEGER PRIMARY KEY AUTOINCREMENT,
        name  TEXT    NOT NULL,
        type  TEXT    NOT NULL CHECK (type IN ('income','expense')),
        icon  TEXT    NOT NULL,
        color INTEGER NOT NULL,
        parent_id INTEGER,
        UNIQUE (name, type)
      )
    ''');
    await db.execute('''
      CREATE TABLE transactions (
        id          INTEGER PRIMARY KEY AUTOINCREMENT,
        category_id INTEGER NOT NULL
                    REFERENCES categories(id) ON DELETE RESTRICT,
        amount      INTEGER NOT NULL CHECK (amount > 0),
        note        TEXT,
        date        TEXT    NOT NULL,
        created_at  TEXT    NOT NULL DEFAULT CURRENT_TIMESTAMP
      )
    ''');
    await db.execute('CREATE INDEX idx_trx_date ON transactions(date)');
    await db.execute(
        'CREATE INDEX idx_trx_category ON transactions(category_id)');
    await _createBudgetTables(db);
    await _seed(db, _defaultCategories);
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await _createBudgetTables(db);
    }
    if (oldVersion < 3) {
      await _mergeBudgetCategories(db);
    }
    if (oldVersion < 4) {
      await db.execute('ALTER TABLE categories ADD COLUMN parent_id INTEGER');
    }
  }

  /// Menggabungkan Tabungan, Kebutuhan, Jajan, dan Main ke "Lainnya":
  /// transaksi dipindah, persen budget dijumlahkan, kategori lama dihapus.
  Future<void> _mergeBudgetCategories(DatabaseExecutor db) async {
    const names = ['Tabungan', 'Kebutuhan', 'Jajan', 'Main'];
    final nameMarks = List.filled(names.length, '?').join(',');
    final old = await db.rawQuery(
        "SELECT id FROM categories WHERE type = 'expense' AND name IN ($nameMarks)",
        names);
    if (old.isEmpty) return;
    final oldIds = [for (final r in old) r['id'] as int];
    final idMarks = List.filled(oldIds.length, '?').join(',');

    var target = Sqflite.firstIntValue(await db.rawQuery(
        "SELECT id FROM categories WHERE name = 'Lainnya' AND type = 'expense'"));
    target ??= await db.insert('categories', {
      'name': 'Lainnya',
      'type': 'expense',
      'icon': 'more',
      'color': 0xFF757575,
    });

    final sum = await db.rawQuery(
        'SELECT COALESCE(SUM(percent), 0) AS p FROM budgets WHERE category_id IN ($idMarks)',
        oldIds);
    final moved = (sum.first['p'] as num).toDouble();
    if (moved > 0) {
      final current = await db
          .query('budgets', where: 'category_id = ?', whereArgs: [target]);
      final existing =
          current.isEmpty ? 0.0 : (current.first['percent'] as num).toDouble();
      await db.insert('budgets',
          {'category_id': target, 'percent': existing + moved},
          conflictAlgorithm: ConflictAlgorithm.replace);
    }

    await db.rawUpdate(
        'UPDATE transactions SET category_id = ? WHERE category_id IN ($idMarks)',
        [target, ...oldIds]);
    await db.rawDelete('DELETE FROM categories WHERE id IN ($idMarks)', oldIds);
  }

  // ---------- Transaksi ----------

  Future<int> insertTransaction(TransactionModel t) async {
    final db = await database;
    return db.insert('transactions', t.toMap());
  }

  /// [month] opsional: hanya tahun dan bulannya yang dipakai.
  Future<List<TransactionModel>> getTransactions({
    DateTime? month,
    int? categoryId,
    int? limit,
  }) async {
    final db = await database;
    final where = <String>[];
    final args = <Object?>[];
    if (month != null) {
      where.add('t.date >= ? AND t.date < ?');
      args.addAll(_range(month));
    }
    if (categoryId != null) {
      where.add('(t.category_id = ? OR c.parent_id = ?)');
      args.addAll([categoryId, categoryId]);
    }
    final rows = await db.rawQuery('''
      SELECT t.*, c.name AS category_name, c.icon AS category_icon,
             c.color AS category_color, c.type AS category_type
      FROM transactions t
      JOIN categories c ON c.id = t.category_id
      ${where.isEmpty ? '' : 'WHERE ${where.join(' AND ')}'}
      ORDER BY t.date DESC, t.id DESC
      ${limit == null ? '' : 'LIMIT $limit'}
    ''', args);
    return rows.map(TransactionModel.fromMap).toList();
  }

  Future<int> updateTransaction(TransactionModel t) async {
    final id = t.id;
    if (id == null) throw ArgumentError('id transaksi wajib diisi');
    final db = await database;
    return db.update('transactions', t.toMap(),
        where: 'id = ?', whereArgs: [id]);
  }

  Future<int> deleteTransaction(int id) async {
    final db = await database;
    return db.delete('transactions', where: 'id = ?', whereArgs: [id]);
  }

  // ---------- Ringkasan ----------

  /// Tanpa [month] = keseluruhan.
  Future<Summary> getSummary({DateTime? month}) async {
    final db = await database;
    final rows = await db.rawQuery('''
      SELECT
        COALESCE(SUM(CASE WHEN c.type = 'income' THEN t.amount END), 0) AS income,
        COALESCE(SUM(CASE WHEN c.type = 'expense' THEN t.amount END), 0) AS expense
      FROM transactions t
      JOIN categories c ON c.id = t.category_id
      ${month == null ? '' : 'WHERE t.date >= ? AND t.date < ?'}
    ''', month == null ? null : _range(month));
    return Summary(
      income: rows.first['income'] as int,
      expense: rows.first['expense'] as int,
    );
  }

  Future<int> getTotalIncome({DateTime? month}) async =>
      (await getSummary(month: month)).income;

  Future<int> getTotalExpense({DateTime? month}) async =>
      (await getSummary(month: month)).expense;

  Future<int> getBalance({DateTime? month}) async =>
      (await getSummary(month: month)).balance;

  List<String> _range(DateTime m) => [
        TransactionModel.formatDate(Period.start(m)),
        TransactionModel.formatDate(Period.end(m)),
      ];

  // ---------- Transaksi rutin ----------

  /// Catat semua jadwal yang sudah jatuh tempo. Satu transaksi database,
  /// jadi tidak bisa tercatat dua kali.
  Future<void> runRecurring() async {
    final db = await database;
    await db.transaction((txn) async {
      final rows = await txn.query('settings', where: "key = 'recurring'");
      if (rows.isEmpty) return;
      final list = List<Map<String, dynamic>>.from(jsonDecode(rows.first['value'] as String));
      final today = TransactionModel.formatDate(DateTime.now());
      for (final r in list) {
        final exists = await txn.query('categories', where: 'id = ?', whereArgs: [r['category_id']]);
        if (exists.isEmpty) continue;
        var next = DateTime.parse(r['next'] as String);
        for (var i = 0; i < 400 && TransactionModel.formatDate(next).compareTo(today) <= 0; i++) {
          await txn.insert('transactions', TransactionModel(
              categoryId: r['category_id'] as int,
              amount: r['amount'] as int,
              date: next,
              note: r['name'] as String).toMap());
          next = switch (r['freq']) {
            'Harian' => DateTime(next.year, next.month, next.day + 1),
            'Mingguan' => DateTime(next.year, next.month, next.day + 7),
            _ => _nextMonth(next, r['day'] as int),
          };
        }
        r['next'] = TransactionModel.formatDate(next);
      }
      await txn.update('settings', {'value': jsonEncode(list)}, where: "key = 'recurring'");
    });
  }

  /// Tanggal 31 jatuh ke hari terakhir pada bulan yang lebih pendek.
  DateTime _nextMonth(DateTime d, int day) {
    final last = DateTime(d.year, d.month + 2, 0).day;
    return DateTime(d.year, d.month + 1, day < last ? day : last);
  }

  Future<List<Map<String, dynamic>>> getList(String key) async {
    final raw = await getSetting(key);
    return raw == null ? [] : List<Map<String, dynamic>>.from(jsonDecode(raw));
  }

  Future<void> setList(String key, List<Map<String, dynamic>> list) =>
      setSetting(key, jsonEncode(list));

  // ---------- Cadangan ----------

  static const _tables = ['categories', 'transactions', 'budgets', 'settings'];

  Future<Map<String, Object?>> dump() async {
    final db = await database;
    return {
      'app': 'keuanganku',
      for (final t in _tables) t: await db.query(t),
    };
  }

  /// Ganti semua data. Jika ada yang gagal, data lama tetap utuh.
  Future<void> restore(Map<String, dynamic> data) async {
    if (data['app'] != 'keuanganku') {
      throw const FormatException('Bukan file cadangan Keuanganku');
    }
    final db = await database;
    await db.transaction((txn) async {
      for (final t in ['transactions', 'budgets', 'categories', 'settings']) {
        await txn.delete(t);
      }
      for (final t in _tables) {
        for (final row in data[t] as List) {
          await txn.insert(t, Map<String, Object?>.from(row as Map));
        }
      }
    });
  }

  // ---------- Budget ----------

  Future<String?> getSetting(String key) async {
    final db = await database;
    final rows =
        await db.query('settings', where: 'key = ?', whereArgs: [key]);
    return rows.isEmpty ? null : rows.first['value'] as String;
  }

  Future<void> setSetting(String key, String value) async {
    final db = await database;
    await db.insert('settings', {'key': key, 'value': value},
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  /// Gaji (dasar perhitungan budget). 0 jika belum diatur.
  Future<int> getSalary() async {
    final db = await database;
    final rows =
        await db.query('settings', where: 'key = ?', whereArgs: ['salary']);
    if (rows.isEmpty) return 0;
    return int.tryParse(rows.first['value'] as String) ?? 0;
  }

  /// Peta id kategori -> persen dari gaji.
  Future<Map<int, double>> getBudgetPercents() async {
    final db = await database;
    final rows = await db.query('budgets');
    return {
      for (final r in rows)
        r['category_id'] as int: (r['percent'] as num).toDouble(),
    };
  }

  /// Simpan gaji dan pembagian persen sekaligus (atomik).
  Future<void> saveBudget({
    required int salary,
    required Map<int, double> percents,
  }) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.insert('settings', {'key': 'salary', 'value': '$salary'},
          conflictAlgorithm: ConflictAlgorithm.replace);
      await txn.delete('budgets');
      for (final e in percents.entries) {
        if (e.value > 0) {
          await txn.insert('budgets', {'category_id': e.key, 'percent': e.value});
        }
      }
    });
  }

  /// Total pengeluaran per kategori pada [month].
  Future<Map<int, int>> getExpenseByCategory(DateTime month) async {
    final db = await database;
    final rows = await db.rawQuery('''
      SELECT COALESCE(c.parent_id, c.id) AS id, SUM(t.amount) AS total
      FROM transactions t
      JOIN categories c ON c.id = t.category_id
      WHERE c.type = 'expense' AND t.date >= ? AND t.date < ?
      GROUP BY COALESCE(c.parent_id, c.id)
    ''', _range(month));
    return {for (final r in rows) r['id'] as int: r['total'] as int};
  }

  // ---------- Kategori ----------

  Future<List<CategoryModel>> getCategories({TransactionType? type}) async {
    final db = await database;
    final rows = await db.query('categories',
        where: type == null ? null : 'type = ?',
        whereArgs: type == null ? null : [type.name],
        orderBy: 'id');
    return rows.map(CategoryModel.fromMap).toList();
  }

  Future<int> insertCategory(CategoryModel c) async {
    final db = await database;
    return db.insert('categories', c.toMap());
  }

  /// Tipe tidak diubah agar riwayat transaksi tidak berbalik.
  Future<int> updateCategory(CategoryModel c) async {
    final id = c.id;
    if (id == null) throw ArgumentError('id kategori wajib diisi');
    final db = await database;
    return db.update('categories',
        {'name': c.name, 'icon': c.icon, 'color': c.color, 'parent_id': c.parentId},
        where: 'id = ?', whereArgs: [id]);
  }

  /// false jika kategori masih dipakai transaksi.
  Future<bool> deleteCategory(int id) async {
    final db = await database;
    final used = Sqflite.firstIntValue(await db.rawQuery(
        'SELECT (SELECT COUNT(*) FROM transactions WHERE category_id = ?) + '
        '(SELECT COUNT(*) FROM categories WHERE parent_id = ?)',
        [id, id]));
    if ((used ?? 0) > 0) return false;
    await db.delete('categories', where: 'id = ?', whereArgs: [id]);
    return true;
  }
}
