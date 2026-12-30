import '../core/utils/period.dart';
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
    final now = Period.current();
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
    // Empat hari terakhir periode
    if (Period.daysLeft() > 4) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: scheme.primary.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: scheme.primary.withValues(alpha: 0.35)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.event_available, color: scheme.primary),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Periode hampir berakhir! Unduh rekap periode ini ke Excel sekarang',
                    style: TextStyle(fontWeight: FontWeight.w500),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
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
