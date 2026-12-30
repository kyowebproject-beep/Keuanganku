import '../utils/period.dart';
import 'dart:io';

import 'package:excel/excel.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../database/database_helper.dart';
import '../../models/category.dart';
import '../../models/transaction_model.dart';

class ExcelExportService {
  static const _rupiah = CustomNumericNumFormat(formatCode: '"Rp" #,##0');

  Future<void> exportAndShare({required int year, required int month}) async {
    final period = DateTime(year, month);
    final items = (await DatabaseHelper.instance.getTransactions(month: period))
        .reversed
        .toList(); // urut dari tanggal terlama
    if (items.isEmpty) {
      throw StateError('Belum ada transaksi di bulan ini');
    }

    final label = Period.label(period);
    final excel = Excel.createExcel();
    final sheet = excel['Laporan'];
    excel.setDefaultSheet('Laporan');
    excel.delete('Sheet1');

    void put(int col, int row, CellValue value, [CellStyle? style]) {
      sheet.updateCell(
          CellIndex.indexByColumnRow(columnIndex: col, rowIndex: row), value,
          cellStyle: style);
    }

    put(0, 0, TextCellValue('Laporan Keuangan - $label'),
        CellStyle(bold: true, fontSize: 16,
            horizontalAlign: HorizontalAlign.Center));
    sheet.merge(CellIndex.indexByString('A1'), CellIndex.indexByString('F1'));

    const headers = ['No', 'Tanggal', 'Kategori', 'Judul/Catatan',
      'Tipe (Pemasukan/Pengeluaran)', 'Nominal (Rp)'];
    const widths = [6.0, 14.0, 18.0, 36.0, 30.0, 20.0];
    final headerStyle = CellStyle(
      bold: true,
      fontColorHex: ExcelColor.white,
      backgroundColorHex: ExcelColor.fromHexString('#FF00695C'),
      horizontalAlign: HorizontalAlign.Center,
    );
    for (var i = 0; i < headers.length; i++) {
      put(i, 2, TextCellValue(headers[i]), headerStyle);
      sheet.setColumnWidth(i, widths[i]);
    }

    final money = CellStyle(numberFormat: _rupiah);
    for (var i = 0; i < items.length; i++) {
      final t = items[i];
      final row = 3 + i;
      put(0, row, IntCellValue(i + 1));
      put(1, row, DateCellValue(
          year: t.date.year, month: t.date.month, day: t.date.day));
      put(2, row, TextCellValue(t.categoryName ?? '-'));
      put(3, row, TextCellValue(t.note ?? ''));
      put(4, row, TextCellValue(t.type == TransactionType.income
          ? 'Pemasukan'
          : 'Pengeluaran'));
      put(5, row, IntCellValue(t.amount), money);
    }

    // Nomor baris Excel (mulai dari 1)
    const first = 4;
    final last = 3 + items.length;
    final incomeRow = last + 2;
    String sumIf(String type) =>
        'SUMIF(E$first:E$last,"$type",F$first:F$last)';

    final summary = {
      'Total Pemasukan': sumIf('Pemasukan'),
      'Total Pengeluaran': sumIf('Pengeluaran'),
      'Sisa Saldo Bulan Ini': 'F$incomeRow-F${incomeRow + 1}',
    };
    var row = incomeRow - 1; // indeks mulai dari 0
    for (final entry in summary.entries) {
      put(4, row, TextCellValue(entry.key), CellStyle(bold: true));
      put(5, row, FormulaCellValue(entry.value),
          CellStyle(bold: true, numberFormat: _rupiah));
      row++;
    }

    final bytes = excel.encode();
    if (bytes == null) throw StateError('Gagal membuat file Excel');
    final dir = await getTemporaryDirectory();
    final name =
        'Laporan_${TransactionModel.formatDate(period).substring(0, 7)}.xlsx';
    final file = File('${dir.path}/$name');
    await file.writeAsBytes(bytes, flush: true);

    // Pengganti Share.shareXFiles yang sudah deprecated
    await SharePlus.instance.share(ShareParams(files: [
      XFile(file.path,
          mimeType:
              'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet'),
    ]));
  }
}
