import '../../models/category.dart';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../../models/transaction_model.dart';
import '../utils/formatters.dart';

Future<void> sharePdf(String title, String file, List<TransactionModel> items) async {
  var income = 0, expense = 0;
  for (final t in items) {
    t.type == TransactionType.income ? income += t.amount : expense += t.amount;
  }
  // Font bawaan PDF hanya Latin-1: karakter lain (misalnya emoji) diganti
  String safe(String s) => s.replaceAll(RegExp(r'[^\x20-\xFF]'), '?');
  final doc = pw.Document()
    ..addPage(pw.MultiPage(
      maxPages: 500,
      build: (context) => [
        pw.Header(level: 0, text: safe(title)),
        pw.Text('Pemasukan: ${rupiah(income)}'),
        pw.Text('Pengeluaran: ${rupiah(expense)}'),
        pw.Text('Selisih: ${rupiah(income - expense)}'),
        pw.SizedBox(height: 12),
        pw.TableHelper.fromTextArray(
          headers: ['Tanggal', 'Kategori', 'Catatan', 'Nominal'],
          data: [
            for (final t in items)
              [
                tanggal(t.date),
                safe(t.categoryName ?? '-'),
                safe(t.note ?? ''),
                '${t.type == TransactionType.income ? '+' : '-'} ${rupiah(t.amount)}',
              ]
          ],
        ),
      ],
    ));
  final out = File('${(await getTemporaryDirectory()).path}/$file.pdf');
  await out.writeAsBytes(await doc.save());
  await SharePlus.instance.share(ShareParams(files: [XFile(out.path, mimeType: 'application/pdf')]));
}
