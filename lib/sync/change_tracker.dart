import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../core/calc.dart' as calc;
import '../core/formatters.dart';
import '../data/models.dart';

const snapshotDayStatesKey = 'snapshot_day_states_v2';
const snapshotAnnouncementIdsKey = 'snapshot_announcement_ids';
const lastNotifiedClaimPeriodKey = 'last_notified_claim_period';

/// Status kanonis satu tanggal yang menggabungkan persetujuan kehadiran
/// (`/attendances`) dan status laporan harian (`/daily-logs`).
abstract final class DayStatusToken {
  static const approvedPresent = 'approved_present';
  static const approvedLeave = 'approved_leave';
  static const pendingPresent = 'pending_present';
  static const pendingLeave = 'pending_leave';
  static const needAction = 'need_action';
  static const rejected = 'rejected';
  static const absent = 'absent';
}

class StatusChangeItem {
  const StatusChangeItem({
    required this.dateKey,
    required this.previous,
    required this.current,
  });

  final String dateKey;
  final String previous;
  final String current;

  bool get isUrgent =>
      current == DayStatusToken.needAction ||
      current == DayStatusToken.rejected;

  bool get isApproved =>
      current == DayStatusToken.approvedPresent ||
      current == DayStatusToken.approvedLeave;
}

class StatusNotificationBatch {
  const StatusNotificationBatch({
    this.urgentMessage,
    this.approvedMessage,
    this.otherMessage,
  });

  final String? urgentMessage;
  final String? approvedMessage;
  final String? otherMessage;

  bool get isEmpty =>
      urgentMessage == null && approvedMessage == null && otherMessage == null;
}

/// Pemberitahuan jendela pengajuan uang saku atau syarat evaluasi bulanan.
class ClaimWindowNotice {
  const ClaimWindowNotice({
    required this.periodIndex,
    required this.isWindowOpen,
    required this.isReady,
    required this.title,
    required this.subtitle,
    required this.windowKey,
  });

  final int periodIndex;
  final bool isWindowOpen;
  final bool isReady;
  final String title;
  final String subtitle;

  /// Kunci unik per periode (mis. `p4_2027-01-20`) agar notifikasi hanya
  /// terkirim sekali per pembukaan jendela.
  final String windowKey;

  /// Mengevaluasi apakah periode aktif perlu menampilkan banner atau
  /// notifikasi pengajuan uang saku / evaluasi bulanan.
  static ClaimWindowNotice? evaluate({
    required int periodIndex,
    required ClaimSummary? claim,
    required ClaimsReadiness? readiness,
    required DateTime nowUtc,
  }) {
    if (claim != null || readiness == null) return null;
    final opens = readiness.windowOpensAt;
    final closes = readiness.windowClosesAt;
    if (opens == null) return null;

    final openUtc = opens.toUtc();
    final closeUtc = closes?.toUtc();
    final key = 'p${periodIndex}_${calc.dateKey(toWibWallClock(openUtc))}';

    final isOpen = readiness.isWindowOpen ||
        (!nowUtc.isBefore(openUtc) &&
            (closeUtc == null || !nowUtc.isAfter(closeUtc)));
    if (isOpen) {
      final closeLabel =
          closes == null ? '' : ' sampai ${formatDateTimeWib(closes)}';
      if (readiness.ready) {
        return ClaimWindowNotice(
          periodIndex: periodIndex,
          isWindowOpen: true,
          isReady: true,
          title: 'Pengajuan uang saku Periode $periodIndex dibuka',
          subtitle: 'Semua syarat terpenuhi · Ajukan di situs resmi$closeLabel.',
          windowKey: key,
        );
      }
      final blockerHint = _actionableBlockerSummary(readiness);
      return ClaimWindowNotice(
        periodIndex: periodIndex,
        isWindowOpen: true,
        isReady: false,
        title: 'Jendela pengajuan Periode $periodIndex sedang buka',
        subtitle: blockerHint == null
            ? 'Selesaikan syarat di situs resmi$closeLabel.'
            : '$blockerHint · Tutup${closeLabel.replaceFirst(' sampai', '')}.',
        windowKey: key,
      );
    }

    // Jika jendela dibuka dalam 48 jam ke depan dan masih ada syarat peserta
    // yang perlu diselesaikan (evaluasi bulanan / survei akhir), tampilkan
    // pengingat persiapan di Beranda.
    final untilOpen = openUtc.difference(nowUtc);
    if (!untilOpen.isNegative && untilOpen <= const Duration(hours: 48)) {
      final blockerHint = _actionableBlockerSummary(readiness);
      if (blockerHint != null) {
        return ClaimWindowNotice(
          periodIndex: periodIndex,
          isWindowOpen: false,
          isReady: false,
          title: 'Pengajuan Periode $periodIndex dibuka ${formatShortDate(toWibWallClock(openUtc))}',
          subtitle: blockerHint,
          windowKey: key,
        );
      }
    }

    return null;
  }

  static String? _actionableBlockerSummary(ClaimsReadiness readiness) {
    if (readiness.finalSurveyRequired && !readiness.finalSurveyAnswered) {
      return 'Survei akhir peserta belum diisi';
    }
    for (final blocker in readiness.blockers) {
      final lower = blocker.toLowerCase();
      if (lower.contains('periode pengajuan') || lower.contains('jendela')) {
        continue;
      }
      if (lower.contains('evaluasi') || lower.contains('rapor')) {
        return 'Evaluasi bulanan periode ini belum selesai';
      }
      if (lower.contains('survei')) {
        return 'Survei akhir peserta belum diisi';
      }
      if (lower.contains('mentor')) {
        return 'Masih ada kehadiran menunggu keputusan mentor';
      }
      if (lower.contains('rekening') || lower.contains('bank')) {
        return 'Data rekening pencairan belum lengkap';
      }
    }
    return null;
  }
}

/// Pelacak perubahan status kehadiran/logbook lintas latar & foreground.
class StatusChangeTracker {
  const StatusChangeTracker._();

  /// Membangun peta status kanonis per tanggal (`YYYY-MM-DD`) dengan
  /// menggabungkan `attendance` (termasuk izin) dan `dailyLogs`.
  static Map<String, String> buildSnapshot({
    required List<Attendance> attendance,
    required List<DailyLog> logs,
  }) {
    final attByDate = {for (final a in attendance) calc.dateKey(a.date): a};
    final logByDate = {for (final l in logs) calc.dateKey(l.date): l};
    final allDates = <String>{...attByDate.keys, ...logByDate.keys};
    final out = <String, String>{};

    for (final key in allDates) {
      final att = attByDate[key];
      final log = logByDate[key];
      final kind = att == null ? null : calc.statusToKind(att.status);
      final presence = calc.CalendarDay.resolvePresence(
        kind: kind,
        approvalStatus: att?.approvalStatus,
        logState: log?.state,
        hasLog: log != null,
        isHoliday: false,
        isWeekend: false,
        isPast: true,
      );
      final token = switch (presence) {
        calc.PresenceStatus.hadirDisetujui => DayStatusToken.approvedPresent,
        calc.PresenceStatus.izinDisetujui => DayStatusToken.approvedLeave,
        calc.PresenceStatus.menungguMentor => kind == calc.DayKind.leave
            ? DayStatusToken.pendingLeave
            : DayStatusToken.pendingPresent,
        calc.PresenceStatus.perluTindakanAnda => DayStatusToken.needAction,
        calc.PresenceStatus.kehadiranDitolak => DayStatusToken.rejected,
        calc.PresenceStatus.tidakHadir => DayStatusToken.absent,
        calc.PresenceStatus.belumDiisi || calc.PresenceStatus.hariLibur => null,
      };
      if (token != null) {
        out[key] = token;
      }
    }
    return out;
  }

  /// Menghitung daftar perubahan status dari snapshot lama ke snapshot baru.
  static List<StatusChangeItem> diff(
    Map<String, String> previous,
    Map<String, String> current,
  ) {
    if (previous.isEmpty) return const [];
    final changes = <StatusChangeItem>[];
    final sortedKeys = current.keys.toList()..sort();
    for (final key in sortedKeys) {
      final prev = previous[key];
      final curr = current[key]!;
      if (prev != null && prev != curr) {
        changes.add(StatusChangeItem(dateKey: key, previous: prev, current: curr));
      }
    }
    return changes;
  }

  /// Mengelompokkan perubahan status agar persetujuan massal tidak saling
  /// menimpa notifikasi, sementara status revisi/ditolak dipisah sebagai
  /// peringatan prioritas tinggi.
  static StatusNotificationBatch summarize(List<StatusChangeItem> changes) {
    if (changes.isEmpty) return const StatusNotificationBatch();

    final urgent = changes.where((c) => c.isUrgent).toList(growable: false);
    final approved = changes.where((c) => c.isApproved).toList(growable: false);
    final others = changes
        .where((c) => !c.isUrgent && !c.isApproved)
        .toList(growable: false);

    String? urgentMsg;
    if (urgent.length == 1) {
      final item = urgent.first;
      final date = _prettyDate(item.dateKey);
      urgentMsg = item.current == DayStatusToken.needAction
          ? 'Logbook $date perlu diperbaiki — ketuk untuk buka MagangHub'
          : 'Kehadiran $date ditolak mentor — ketuk untuk cek di MagangHub';
    } else if (urgent.length > 1) {
      final dates = urgent.map((e) => _prettyDate(e.dateKey)).take(3).join(', ');
      final suffix = urgent.length > 3 ? ', dll.' : '';
      urgentMsg =
          '${urgent.length} hari perlu perhatian mentor ($dates$suffix) — ketuk untuk buka MagangHub';
    }

    String? approvedMsg;
    if (approved.length == 1) {
      final item = approved.first;
      final date = _prettyDate(item.dateKey);
      approvedMsg = item.current == DayStatusToken.approvedLeave
          ? 'Izin $date disetujui mentor'
          : 'Kehadiran $date disetujui mentor';
    } else if (approved.length > 1) {
      final allLeave =
          approved.every((e) => e.current == DayStatusToken.approvedLeave);
      final noun = allLeave ? 'izin' : 'kehadiran';
      if (approved.length <= 3) {
        final dates = approved.map((e) => _prettyDate(e.dateKey)).join(', ');
        approvedMsg = '${approved.length} $noun disetujui mentor ($dates)';
      } else {
        final first = _prettyDate(approved.first.dateKey);
        final last = _prettyDate(approved.last.dateKey);
        approvedMsg =
            '${approved.length} $noun disetujui mentor ($first – $last)';
      }
    }

    String? otherMsg;
    if (others.isNotEmpty) {
      final last = others.last;
      final date = _prettyDate(last.dateKey);
      otherMsg = 'Status $date diperbarui menjadi ${_tokenLabel(last.current)}';
    }

    return StatusNotificationBatch(
      urgentMessage: urgentMsg,
      approvedMessage: approvedMsg,
      otherMessage: otherMsg,
    );
  }

  /// Menyimpan snapshot terbaru dari foreground (app open / pull-to-refresh)
  /// sehingga worker latar langsung punya baseline untuk mendeteksi persetujuan
  /// berikutnya dan tidak mengirim notifikasi basi.
  static Future<void> persistFromForeground({
    required List<Attendance> attendance,
    required List<DailyLog> logs,
    required List<Announcement> announcements,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final current = buildSnapshot(attendance: attendance, logs: logs);
      final existing = decodeMap(prefs.getString(snapshotDayStatesKey));
      final merged = {...existing, ...current};
      await prefs.setString(snapshotDayStatesKey, jsonEncode(merged));

      final ids = announcements.map((a) => '${a.id}').toSet();
      final existingIds =
          prefs.getStringList(snapshotAnnouncementIdsKey)?.toSet() ??
              <String>{};
      await prefs.setStringList(
        snapshotAnnouncementIdsKey,
        {...existingIds, ...ids}.toList(growable: false),
      );
    } catch (_) {}
  }

  static Map<String, String> decodeMap(String? raw) {
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return decoded.map((k, v) => MapEntry('$k', '$v'));
      }
    } catch (_) {}
    return {};
  }

  static String _prettyDate(String key) {
    final parsed = parseIsoDate(key);
    return parsed == null ? key : formatShortDate(parsed);
  }

  static String _tokenLabel(String token) => switch (token) {
        DayStatusToken.approvedPresent => 'hadir disetujui',
        DayStatusToken.approvedLeave => 'izin disetujui',
        DayStatusToken.pendingPresent ||
        DayStatusToken.pendingLeave =>
          'menunggu review mentor',
        DayStatusToken.needAction => 'perlu tindakan Anda',
        DayStatusToken.rejected => 'ditolak mentor',
        DayStatusToken.absent => 'tidak hadir',
        _ => token,
      };
}
