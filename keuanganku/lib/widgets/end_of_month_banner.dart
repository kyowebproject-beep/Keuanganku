import 'package:flutter/material.dart';

import '../core/services/excel_export_service.dart';

class EndOfMonthBanner extends StatefulWidget {
  const EndOfMonthBanner({super.key});

  @override
  State<EndOfMonthBanner> createState() => _EndOfMonthBannerState();
}

class _EndOfMonthBannerState extends State<EndOfMonthBanner> {
  bool _busy = false;

  Future<void> _export() async {
    setState(() => _busy = true);
    final now = DateTime.now();
    try {
      await ExcelExportService()
          .exportAndShare(year: now.year, month: now.month);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(e is StateError ? e.message : 'Gagal ekspor: $e')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Tanggal 28 sampai akhir bulan
    if (DateTime.now().day < 28) return const SizedBox.shrink();
    return Card(
      color: Theme.of(context).colorScheme.tertiaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
                'Sudah akhir bulan! Unduh rekap keuangan bulan ini ke Excel sekarang'),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: _busy ? null : _export,
              icon: const Icon(Icons.table_view),
              label: Text(_busy ? 'Menyiapkan...' : 'Ekspor Excel'),
            ),
          ],
        ),
      ),
    );
  }
}
