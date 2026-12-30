import 'widgets/app_lock.dart';
import 'core/theme/app_theme.dart';
import 'core/utils/period.dart';
import 'database/database_helper.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'core/theme/theme_controller.dart';
import 'screens/dashboard/dashboard_screen.dart';

const _seed = Color(0xFF2563EB);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('id_ID');
  await ThemeController.load();
  final day = await DatabaseHelper.instance.getSetting('start_day');
  Period.startDay = int.tryParse(day ?? '') ?? 25;
  runApp(const KeuanganApp());
}

class KeuanganApp extends StatelessWidget {
  const KeuanganApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: ThemeController.mode,
      builder: (context, mode, child) => MaterialApp(
        title: 'Keuanganku',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(Brightness.light),
        darkTheme: buildTheme(Brightness.dark),
        themeMode: mode,
        locale: const Locale('id', 'ID'),
        supportedLocales: const [Locale('id', 'ID')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        builder: (context, child) => LockGate(child: child!),
        home: const DashboardScreen(),
      ),
    );
  }
}
