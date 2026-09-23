import 'package:intl/intl.dart';

final _rupiah = NumberFormat.currency(locale: 'id_ID', symbol: 'Rp', decimalDigits: 0);
final _dayMonth = DateFormat('d MMM yyyy', 'id_ID');
final _fullDay = DateFormat('EEEE, d MMMM yyyy', 'id_ID');
final _time = DateFormat('HH:mm', 'id_ID');

String formatRupiah(num value) => _rupiah.format(value);

/// Versi ringkas untuk kartu kecil: Rp741rb, Rp1,2jt.
String formatRupiahCompact(num value) {
  final absolute = value.abs();
  if (absolute >= 1000000) {
    final millions = value / 1000000;
    final text = millions.toStringAsFixed(millions >= 10 ? 0 : 1);
    return 'Rp${text.replaceAll('.', ',').replaceAll(',0', '')}jt';
  }
  if (absolute >= 1000) {
    return 'Rp${(value / 1000).round()}rb';
  }
  return formatRupiah(value);
}

String formatDate(DateTime? date) => date == null ? '-' : _dayMonth.format(date);

String formatFullDate(DateTime date) => _fullDay.format(date);

String formatTime(DateTime date) => _time.format(date);

String formatCountdown(Duration duration) {
  if (duration.isNegative) return '0m';
  final hours = duration.inHours;
  final minutes = duration.inMinutes % 60;
  if (hours > 0) return '${hours}j ${minutes.toString().padLeft(2, '0')}m';
  return '${minutes}m';
}

DateTime? parseIsoDate(String? value) {
  if (value == null || value.isEmpty) return null;
  final parsed = DateTime.tryParse(value);
  if (parsed == null) return null;
  final local = parsed.toLocal();
  return DateTime(local.year, local.month, local.day);
}

DateTime? parseIsoMoment(String? value) {
  if (value == null || value.isEmpty) return null;
  return DateTime.tryParse(value)?.toLocal();
}

String greetingFor(DateTime now) {
  final hour = now.hour;
  if (hour < 11) return 'Selamat pagi';
  if (hour < 15) return 'Selamat siang';
  if (hour < 18) return 'Selamat sore';
  return 'Selamat malam';
}
