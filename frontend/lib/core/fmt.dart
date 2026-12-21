import 'package:intl/intl.dart';

/// Formatting helpers for dates, times, money and labels.
class Fmt {
  static final _d = DateFormat('dd MMM yyyy');
  static final _dt = DateFormat('dd MMM yyyy, hh:mm a');
  static final _t = DateFormat('hh:mm a');
  static final _num = NumberFormat('#,##0.00');
  static final _day = DateFormat('EEE, dd MMM');

  static DateTime? parse(dynamic v) => v == null ? null : DateTime.tryParse(v.toString());
  static String date(dynamic v) => parse(v) == null ? '-' : _d.format(parse(v)!);
  static String dateTime(dynamic v) => parse(v) == null ? '-' : _dt.format(parse(v)!);
  static String time(dynamic v) {
    if (v == null) return '-';
    final s = v.toString();
    final dt = s.contains('T') ? DateTime.tryParse(s) : DateTime.tryParse('2000-01-01T$s');
    return dt == null ? s : _t.format(dt);
  }

  static String day(DateTime d) => _day.format(d);
  static String iso(DateTime d) => DateFormat('yyyy-MM-dd').format(d);
  static String isoDateTime(DateTime d) => DateFormat("yyyy-MM-dd'T'HH:mm:ss").format(d);
  static String money(dynamic v, [String currency = 'LKR']) => '$currency ${_num.format(num.tryParse('$v') ?? 0)}';
  static String number(dynamic v) => _num.format(num.tryParse('$v') ?? 0);

  /// IN_CONSULTATION -> In consultation
  static String label(dynamic v) {
    if (v == null) return '-';
    final s = v.toString().replaceAll('_', ' ').toLowerCase();
    return s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
  }

  static String doctorName(dynamic d) {
    if (d == null) return '-';
    if (d['name'] != null) return d['name'];
    final e = d['employee'];
    return e == null ? '-' : 'Dr. ${e['firstName']} ${e['lastName']}';
  }

  static String patientName(dynamic p) => p == null ? '-' : '${p['firstName']} ${p['lastName']}';
}
