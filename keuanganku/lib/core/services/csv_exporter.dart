import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../models/category.dart';
import '../../models/transaction_model.dart';

String _cell(String value) {
  // Cegah teks dibaca Excel sebagai rumus
  final safe = RegExp(r'^[=+\-@]').hasMatch(value) ? "'$value" : value;
  return '"${safe.replaceAll('"', '""')}"';
}

Future<void> exportCsv(List<TransactionModel> items, DateTime month) async {
  final name = 'laporan_${TransactionModel.formatDate(month).substring(0, 7)}';
  final lines = [
    'Tanggal;Jenis;Kategori;Catatan;Nominal',
    ...items.map((t) => [
          TransactionModel.formatDate(t.date),
          t.type == TransactionType.income ? 'Pemasukan' : 'Pengeluaran',
          _cell(t.categoryName ?? ''),
          _cell(t.note ?? ''),
          '${t.amount}',
        ].join(';')),
  ];
  final dir = await getTemporaryDirectory();
  final file = File('${dir.path}/$name.csv');
  // \uFEFF (BOM) agar Excel membaca UTF-8 dengan benar
  await file.writeAsString('\uFEFF${lines.join('\r\n')}');
  await SharePlus.instance.share(
    ShareParams(files: [XFile(file.path, mimeType: 'text/csv')]),
  );
}
