import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

const incomeColor = Color(0xFF2E7D32);
const expenseColor = Color(0xFFC62828);

String rupiah(int value) =>
    '${value < 0 ? '-' : ''}Rp ${NumberFormat.decimalPattern('id_ID').format(value.abs())}';

String tanggal(DateTime d) => DateFormat('d MMM yyyy', 'id_ID').format(d);

const categoryIcons = <String, IconData>{
  'work': Icons.work,
  'gift': Icons.card_giftcard,
  'food': Icons.restaurant,
  'transport': Icons.directions_bus,
  'bill': Icons.receipt_long,
  'shopping': Icons.shopping_bag,
  'more': Icons.more_horiz,
  'savings': Icons.savings,
  'home': Icons.home,
  'snack': Icons.fastfood,
  'game': Icons.sports_esports,
};

IconData iconFor(String? key) => categoryIcons[key] ?? Icons.category;

class ThousandsFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
      TextEditingValue oldValue, TextEditingValue newValue) {
    final digits = newValue.text.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) return const TextEditingValue();
    if (digits.length > 12) return oldValue;
    final text =
        NumberFormat.decimalPattern('id_ID').format(int.parse(digits));
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}
