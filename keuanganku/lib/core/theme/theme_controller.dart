import 'package:flutter/material.dart';

import '../../database/database_helper.dart';

/// Menyimpan pilihan mode terang/gelap dan mengingatnya di database.
class ThemeController {
  static final mode = ValueNotifier<ThemeMode>(ThemeMode.system);

  static Future<void> load() async {
    try {
      final saved = await DatabaseHelper.instance.getSetting('theme_mode');
      mode.value = switch (saved) {
        'dark' => ThemeMode.dark,
        'light' => ThemeMode.light,
        _ => ThemeMode.system,
      };
    } catch (_) {
      // Gagal membaca pengaturan: pakai mode sistem
    }
  }

  static Future<void> toggle(Brightness current) async {
    final next =
        current == Brightness.dark ? ThemeMode.light : ThemeMode.dark;
    mode.value = next;
    try {
      await DatabaseHelper.instance.setSetting(
          'theme_mode', next == ThemeMode.dark ? 'dark' : 'light');
    } catch (_) {
      // Pilihan tetap berlaku selama app terbuka
    }
  }
}
