import 'package:intl/intl.dart';

/// Periode gajian. DateTime(tahun, bulan) berarti periode yang MULAI di bulan itu.
class Period {
  static int startDay = 25;
  static DateTime of(DateTime d) =>
      DateTime(d.year, d.day >= startDay ? d.month : d.month - 1);
  static DateTime current() => of(DateTime.now());
  static DateTime start(DateTime m) => DateTime(m.year, m.month, startDay);
  static DateTime end(DateTime m) => DateTime(m.year, m.month + 1, startDay);
  static int daysLeft() {
    final n = DateTime.now(), e = end(current());
    return DateTime.utc(e.year, e.month, e.day)
        .difference(DateTime.utc(n.year, n.month, n.day))
        .inDays;
  }

  static String label(DateTime m) {
    if (startDay == 1) return DateFormat('MMMM yyyy', 'id_ID').format(m);
    final last = DateTime(m.year, m.month + 1, startDay - 1);
    return '${DateFormat('d MMM', 'id_ID').format(start(m))} - ${DateFormat('d MMM yyyy', 'id_ID').format(last)}';
  }
}
