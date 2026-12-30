import 'category.dart';

class TransactionModel {
  final int? id;
  final int categoryId;
  final int amount; // Rupiah, selalu positif
  final String? note;
  final DateTime date;

  // Hasil JOIN, hanya untuk dibaca (tidak ikut disimpan)
  final String? categoryName;
  final String? categoryIcon;
  final int? categoryColor;
  final TransactionType? type;

  const TransactionModel({
    this.id,
    required this.categoryId,
    required this.amount,
    required this.date,
    this.note,
    this.categoryName,
    this.categoryIcon,
    this.categoryColor,
    this.type,
  });

  static String formatDate(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'category_id': categoryId,
        'amount': amount,
        'note': note,
        'date': formatDate(date),
      };

  factory TransactionModel.fromMap(Map<String, Object?> map) {
    final type = map['category_type'] as String?;
    return TransactionModel(
      id: map['id'] as int?,
      categoryId: map['category_id'] as int,
      amount: map['amount'] as int,
      note: map['note'] as String?,
      date: DateTime.parse(map['date'] as String),
      categoryName: map['category_name'] as String?,
      categoryIcon: map['category_icon'] as String?,
      categoryColor: map['category_color'] as int?,
      type: type == null ? null : TransactionType.values.byName(type),
    );
  }
}
