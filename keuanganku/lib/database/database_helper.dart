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
      version: 1,
      onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
      onCreate: _onCreate,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE categories (
        id    INTEGER PRIMARY KEY AUTOINCREMENT,
        name  TEXT    NOT NULL,
        type  TEXT    NOT NULL CHECK (type IN ('income','expense')),
        icon  TEXT    NOT NULL,
        color INTEGER NOT NULL,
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

    const defaults = [
      ['Gaji', 'income', 'work', 0xFF2E7D32],
      ['Bonus', 'income', 'gift', 0xFF43A047],
      ['Lainnya', 'income', 'more', 0xFF66BB6A],
      ['Makan', 'expense', 'food', 0xFFE53935],
      ['Transportasi', 'expense', 'transport', 0xFFFB8C00],
      ['Tagihan', 'expense', 'bill', 0xFF8E24AA],
      ['Belanja', 'expense', 'shopping', 0xFFD81B60],
      ['Lainnya', 'expense', 'more', 0xFF757575],
    ];
    final batch = db.batch();
    for (final c in defaults) {
      batch.insert('categories',
          {'name': c[0], 'type': c[1], 'icon': c[2], 'color': c[3]});
    }
    await batch.commit(noResult: true);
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
      where.add('t.date LIKE ?');
      args.add(_monthPattern(month));
    }
    if (categoryId != null) {
      where.add('t.category_id = ?');
      args.add(categoryId);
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
      ${month == null ? '' : 'WHERE t.date LIKE ?'}
    ''', month == null ? null : [_monthPattern(month)]);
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

  String _monthPattern(DateTime m) =>
      '${TransactionModel.formatDate(m).substring(0, 7)}%';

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
        {'name': c.name, 'icon': c.icon, 'color': c.color},
        where: 'id = ?', whereArgs: [id]);
  }

  /// false jika kategori masih dipakai transaksi.
  Future<bool> deleteCategory(int id) async {
    final db = await database;
    final used = Sqflite.firstIntValue(await db.rawQuery(
        'SELECT COUNT(*) FROM transactions WHERE category_id = ?', [id]));
    if ((used ?? 0) > 0) return false;
    await db.delete('categories', where: 'id = ?', whereArgs: [id]);
    return true;
  }
}
