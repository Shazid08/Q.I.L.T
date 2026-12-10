import 'package:intl/intl.dart';

String formatMoney(num? value, [String? currencyCode]) {
  final amount = (value ?? 0).toDouble();
  final code = (currencyCode ?? 'INR').toUpperCase();
  final symbol = switch (code) {
    'INR' => '₹',
    'USD' => r'$',
    'EUR' => '€',
    'GBP' => '£',
    'AED' => 'AED ',
    _ => '$code ',
  };
  final locale = code == 'INR' ? 'en_IN' : 'en_US';
  final formatter = NumberFormat.currency(
    locale: locale,
    symbol: symbol,
    decimalDigits: 2,
  );
  return formatter.format(amount);
}

String formatDateShort(String? isoDate) {
  if (isoDate == null || isoDate.trim().isEmpty) return '—';
  final parsed = DateTime.tryParse(isoDate);
  if (parsed == null) return isoDate;
  return DateFormat('dd MMM yyyy').format(parsed);
}

String todayIsoDate() {
  return DateFormat('yyyy-MM-dd').format(DateTime.now());
}

String formatQty(num value) {
  final d = value.toDouble();
  if (d == d.roundToDouble()) return d.toInt().toString();
  return d.toStringAsFixed(2);
}
