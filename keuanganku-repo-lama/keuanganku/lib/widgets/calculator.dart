import 'package:flutter/material.dart';

import '../core/utils/formatters.dart';

/// Hitung + - × ÷ dengan × ÷ didahulukan. null jika belum lengkap.
int? evaluate(String text) {
  final parts = RegExp(r'\d+|[+\-×÷]').allMatches(text).map((m) => m[0]!).toList();
  if (parts.isEmpty || parts.length.isEven) return null;
  var total = 0.0, sign = 1.0;
  var term = double.parse(parts.first);
  for (var i = 1; i < parts.length; i += 2) {
    final n = double.parse(parts[i + 1]);
    switch (parts[i]) {
      case '×':
        term *= n;
      case '÷':
        if (n == 0) return null;
        term /= n;
      default:
        total += sign * term;
        sign = parts[i] == '+' ? 1 : -1;
        term = n;
    }
  }
  final result = total + sign * term;
  return result.isFinite && result.abs() < 1e13 ? result.round() : null;
}

Future<int?> showCalculator(BuildContext context, String start) {
  var text = start;
  const keys = ['7', '8', '9', '÷', '4', '5', '6', '×', '1', '2', '3', '-', '0', '000', '⌫', '+'];
  return showModalBottomSheet<int>(
    context: context,
    isScrollControlled: true,
    builder: (context) => StatefulBuilder(builder: (context, set) {
      final value = evaluate(text);
      final last = text.isEmpty ? '' : text[text.length - 1];
      final isOp = '+-×÷'.contains(last);
      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(text.isEmpty ? '0' : text, style: const TextStyle(fontSize: 22)),
            Text(value == null ? '-' : rupiah(value)),
            GridView.count(
              crossAxisCount: 4,
              childAspectRatio: 1.8,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                for (final k in keys)
                  TextButton(
                    onPressed: () => set(() {
                      if (k == '⌫') {
                        if (text.isNotEmpty) text = text.substring(0, text.length - 1);
                      } else if ('+-×÷'.contains(k)) {
                        if (text.isNotEmpty) text = (isOp ? text.substring(0, text.length - 1) : text) + k;
                      } else if (text.length < 30) {
                        text += k;
                      }
                    }),
                    child: Text(k, style: const TextStyle(fontSize: 22)),
                  ),
              ],
            ),
            FilledButton(
              onPressed: value != null && value > 0 ? () => Navigator.pop(context, value) : null,
              child: const Text('Pakai hasil'),
            ),
          ]),
        ),
      );
    }),
  );
}
