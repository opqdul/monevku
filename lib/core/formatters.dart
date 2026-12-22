import 'package:intl/intl.dart';

final _rupiah = NumberFormat.currency(locale: 'id_ID', symbol: 'Rp', decimalDigits: 0);
final _dayMonth = DateFormat('d MMM yyyy', 'id_ID');
final _shortDayMonth = DateFormat('d MMM', 'id_ID');
final _fullDay = DateFormat('EEEE, d MMMM yyyy', 'id_ID');
final _time = DateFormat('HH:mm', 'id_ID');
final _dateTime = DateFormat('d MMM yyyy, HH:mm', 'id_ID');
final _weekdayName = DateFormat('EEEE', 'id_ID');

const _wibOffset = Duration(hours: 7);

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

String formatShortDate(DateTime? date) =>
    date == null ? '-' : _shortDayMonth.format(date);

String formatFullDate(DateTime date) => _fullDay.format(date);

String formatTime(DateTime date) => _time.format(date);

String formatDateTimeWib(DateTime? date) {
  if (date == null) return '-';
  return '${_dateTime.format(toWibWallClock(date))} WIB';
}

String formatWeekdayName(DateTime date) => _weekdayName.format(date);

String formatCountdown(Duration duration) {
  if (duration.isNegative) return '0m';
  final hours = duration.inHours;
  final minutes = duration.inMinutes % 60;
  if (hours > 0) return '${hours}j ${minutes.toString().padLeft(2, '0')}m';
  return '${minutes}m';
}

/// Mengonversi momen apa pun (UTC atau lokal WITA/WIT/WIB) ke jam dinding WIB
/// (`Asia/Jakarta`, UTC+7) sebagai `DateTime` non-UTC agar batas 23:59 WIB
/// konsisten di seluruh Indonesia.
DateTime toWibWallClock(DateTime moment) {
  final shifted = moment.toUtc().add(_wibOffset);
  return DateTime(
    shifted.year,
    shifted.month,
    shifted.day,
    shifted.hour,
    shifted.minute,
    shifted.second,
    shifted.millisecond,
  );
}

/// Batas akhir pengisian logbook pada tanggal WIB yang diberikan (23:59:59 WIB).
DateTime wibMidnightAfter(DateTime wibWallClock) =>
    DateTime(wibWallClock.year, wibWallClock.month, wibWallClock.day)
        .add(const Duration(days: 1));

/// Mem-parsing tanggal kalender dari ISO string tanpa bergeser hari pada
/// perangkat WITA/WIT/UTC.
DateTime? parseIsoDate(String? value) {
  if (value == null || value.isEmpty) return null;
  final trimmed = value.trim();
  // Format tanggal murni YYYY-MM-DD tidak punya zona waktu.
  if (trimmed.length == 10 && trimmed[4] == '-' && trimmed[7] == '-') {
    final parsed = DateTime.tryParse(trimmed);
    if (parsed == null) return null;
    return DateTime(parsed.year, parsed.month, parsed.day);
  }
  final parsed = DateTime.tryParse(trimmed);
  if (parsed == null) return null;
  final wib = parsed.isUtc ? parsed.add(_wibOffset) : parsed;
  return DateTime(wib.year, wib.month, wib.day);
}

DateTime? parseIsoMoment(String? value) {
  if (value == null || value.isEmpty) return null;
  return DateTime.tryParse(value)?.toLocal();
}

/// Terjemahan ramah pengguna untuk enum status kehadiran API MagangHub.
String formatAttendanceStatusLabel(String? status) {
  switch (status?.trim().toUpperCase()) {
    case 'PRESENT':
    case 'HADIR':
    case 'HADIR_KERJA':
    case 'IN_OFFICE':
    case 'WFO':
    case 'WFH':
      return 'Hadir';
    case 'ON_LEAVE':
    case 'ONLEAVE':
    case 'LEAVE':
    case 'PERMISSION':
    case 'IZIN':
    case 'SICK':
    case 'SAKIT':
    case 'CUTI':
    case 'DISPENSATION':
    case 'DISPENSASI':
      return 'Tidak Hadir Dengan Keterangan';
    case 'ABSENT':
    case 'ALPA':
    case 'ALPHA':
    case 'TIDAK_HADIR':
      return 'Tidak Hadir Tanpa Keterangan';
    default:
      return status == null || status.trim().isEmpty ? '-' : status;
  }
}

/// Terjemahan ramah pengguna untuk enum status persetujuan mentor.
String formatApprovalStatusLabel(String? status) {
  switch (status?.trim().toUpperCase()) {
    case 'APPROVED':
    case 'DISETUJUI':
      return 'Disetujui mentor';
    case 'PENDING':
    case 'WAITING_MENTOR':
    case 'SUBMITTED':
    case 'MENUNGGU':
      return 'Menunggu review mentor';
    case 'REVISION':
    case 'REVISI':
    case 'NEED_ACTION':
    case 'ACTION_REQUIRED':
    case 'PERLU_TINDAKAN':
      return 'Perlu diperbaiki';
    case 'REJECTED':
    case 'DITOLAK':
      return 'Ditolak mentor';
    default:
      return status == null || status.trim().isEmpty
          ? 'Belum ada review'
          : status;
  }
}
