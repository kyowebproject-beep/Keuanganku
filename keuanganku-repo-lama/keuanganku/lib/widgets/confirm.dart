import 'package:flutter/material.dart';

import '../database/database_helper.dart';
import '../models/transaction_model.dart';

void showUndo(BuildContext context, TransactionModel t, Future<void> Function() reload) {
  final messenger = ScaffoldMessenger.of(context);
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(SnackBar(
    content: const Text('Transaksi dihapus'),
    duration: const Duration(seconds: 5),
    showCloseIcon: true,
    action: SnackBarAction(
      label: 'Urungkan',
      onPressed: () async {
        await DatabaseHelper.instance.insertTransaction(t);
        await reload();
      },
    ),
  ));
}

Future<bool> confirm(BuildContext context, String title, String action,
        [String? message]) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: message == null ? null : Text(message),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Batal')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(action)),
        ],
      ),
    ) ??
    false;
