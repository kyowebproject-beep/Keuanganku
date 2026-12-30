import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

bool _isDark(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark;

Color incomeColor(BuildContext context) =>
    _isDark(context) ? const Color(0xFF4ADE80) : const Color(0xFF2E7D32);

Color expenseColor(BuildContext context) =>
    _isDark(context) ? const Color(0xFFF87171) : const Color(0xFFC62828);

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
  'savings': Icons.savings,
  'card': Icons.credit_card,
  'invest': Icons.trending_up,
  'coffee': Icons.coffee,
  'fuel': Icons.local_gas_station,
  'home': Icons.home,
  'electric': Icons.bolt,
  'health': Icons.local_hospital,
  'school': Icons.school,
  'phone': Icons.phone_android,
  'family': Icons.family_restroom,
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

/// Gaya input yang seragam: terisi, sudut membulat, garis tipis.
InputDecoration fieldDecoration(
  BuildContext context, {
  String? label,
  String? hint,
  String? prefix,
  TextStyle? prefixStyle,
  String? suffix,
  bool dense = false,
}) {
  final scheme = Theme.of(context).colorScheme;
  OutlineInputBorder border(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: color, width: width),
      );
  return InputDecoration(
    labelText: label,
    hintText: hint,
    prefixText: prefix,
    prefixStyle: prefixStyle,
    suffixText: suffix,
    isDense: dense,
    filled: true,
    fillColor: scheme.surfaceContainerLow,
    contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: dense ? 12 : 16),
    border: border(scheme.outlineVariant),
    enabledBorder: border(scheme.outlineVariant),
    focusedBorder: border(scheme.primary, 1.6),
    errorBorder: border(scheme.error),
    focusedErrorBorder: border(scheme.error, 1.6),
  );
}
