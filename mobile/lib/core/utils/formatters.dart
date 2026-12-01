import 'package:intl/intl.dart';

/// Parses JSON numeric or string decimal fields safely.
double parseDecimal(dynamic value, [double fallback = 0.0]) {
  if (value == null) return fallback;
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value.trim()) ?? fallback;
  return fallback;
}

double? parseNullableDecimal(dynamic value) {
  if (value == null) return null;
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value.trim());
  return null;
}

DateTime? parseDateTime(dynamic value) {
  if (value is String && value.trim().isNotEmpty) {
    return DateTime.tryParse(value.trim());
  }
  return null;
}

String formatMoney(num amount, String currencyCode) {
  final code = currencyCode.trim().isEmpty ? 'USD' : currencyCode.trim().toUpperCase();
  try {
    final decimals = (code == 'JPY' || code == 'KRW') ? 0 : 2;
    if (code == 'USD') {
      return NumberFormat.currency(symbol: r'$', decimalDigits: decimals).format(amount);
    }
    return NumberFormat.currency(name: code, symbol: '$code ', decimalDigits: decimals)
        .format(amount);
  } catch (_) {
    return '$code ${amount.toStringAsFixed(2)}';
  }
}

String formatShortDate(DateTime? date) {
  if (date == null) return '—';
  return DateFormat('MMM d, y').format(date.toLocal());
}

String formatApiDate(DateTime date) {
  return DateFormat('yyyy-MM-dd').format(date);
}

String formatDateTime(DateTime? dt) {
  if (dt == null) return '—';
  return DateFormat('MMM d, y · HH:mm').format(dt.toLocal());
}

String weekdayName(int dayOfWeek) {
  const names = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  if (dayOfWeek < 0 || dayOfWeek >= names.length) return 'Day';
  return names[dayOfWeek];
}
