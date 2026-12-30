import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../../database/database_helper.dart';
import '../../models/transaction_model.dart';

Future<Directory> _folder() async {
  final base = await getExternalStorageDirectory() ?? await getApplicationDocumentsDirectory();
  return Directory('${base.path}/cadangan').create(recursive: true);
}

/// File terbaru lebih dulu.
Future<List<File>> autoBackups() async {
  final files = (await _folder()).listSync().whereType<File>().toList();
  files.sort((a, b) => b.path.compareTo(a.path));
  return files;
}

Future<void> runAutoBackup() async {
  final db = DatabaseHelper.instance;
  final days = int.tryParse(await db.getSetting('auto_days') ?? '') ?? 0;
  if (days == 0) return;
  final last = DateTime.tryParse(await db.getSetting('auto_last') ?? '');
  final now = DateTime.now();
  final today = TransactionModel.formatDate(now);
  if (last != null && DateTime.parse(today).difference(last).inDays < days) return;
  final file = File('${(await _folder()).path}/otomatis_$today.json');
  await file.writeAsString(jsonEncode(await db.dump()), flush: true);
  await db.setSetting('auto_last', today);
  for (final old in (await autoBackups()).skip(4)) {
    await old.delete();
  }
}
