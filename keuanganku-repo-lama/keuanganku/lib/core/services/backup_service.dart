import 'dart:convert';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../database/database_helper.dart';
import '../../models/transaction_model.dart';

Future<void> shareBackup() async {
  final data = await DatabaseHelper.instance.dump();
  final dir = await getTemporaryDirectory();
  final file = File(
      '${dir.path}/cadangan_keuanganku_${TransactionModel.formatDate(DateTime.now())}.json');
  await file.writeAsString(jsonEncode(data), flush: true);
  await SharePlus.instance.share(ShareParams(files: [XFile(file.path)]));
}

/// null jika batal memilih file.
Future<Map<String, dynamic>?> pickBackup() async {
  final file = await openFile();
  if (file == null) return null;
  return jsonDecode(await file.readAsString()) as Map<String, dynamic>;
}
