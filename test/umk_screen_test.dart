import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:monevku/core/calc.dart';
import 'package:monevku/data/models.dart';
import 'package:monevku/providers.dart';
import 'package:monevku/ui/pages/beranda_page.dart';
import 'package:monevku/ui/pages/other_pages.dart';
import 'package:monevku/ui/theme/app_theme.dart';

/// Meniru laporan teman pengguna: wilayahnya belum punya acuan UMK, dan dulu
/// seluruh hitungan ikut menjadi nol sehingga terlihat seperti aplikasi rusak.
void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID');
  });

  final periodStart = DateTime(2026, 9, 21);
  final periodEnd = DateTime(2026, 10, 20);

  BerandaState buildState({required int? umk, required String? regencyName}) {
    final attendance = [
      for (final day in [22, 23, 24, 25])
        Attendance(
          id: day,
          date: DateTime(2026, 9, day),
          status: 'PRESENT',
          approvalStatus: 'APPROVED',
        ),
    ];
    final breakdown = StipendCalculator.compute(
      umk: umk,
      periodStart: periodStart,
      periodEnd: periodEnd,
      today: DateTime(2026, 9, 26),
      offWeekdays: const {DateTime.saturday, DateTime.sunday},
      holidays: const {},
      attendance: [
        for (final item in attendance)
          AttendanceDay(date: item.date, kind: DayKind.present, approved: true),
      ],
    );

    return BerandaState(
      view: BerandaViewData(
        name: 'Peserta',
        unit: 'Unit',
        logbookStatus: LogbookStatus.empty,
        countdown: const Duration(hours: 5),
        leaveUsed: 0,
        leaveQuota: 3,
        umk: umk,
        regencyName: regencyName,
        realized: breakdown.realized,
        projection: breakdown.projection,
        presentDays: breakdown.presentDays,
        paidDays: breakdown.presentDays,
        notReportedDays: 0,
        workdaysElapsed: breakdown.workdaysElapsed,
        workdaysTotal: breakdown.workdaysInPeriod,
        periodIndex: 1,
        periodStart: periodStart,
        periodEnd: periodEnd,
        unreadAnnouncements: 0,
      ),
      profile: const Profile(id: 'x', name: 'Peserta', regencyName: 'KABUPATEN LAIN'),
      attendance: attendance,
      logs: const [],
      holidays: const [],
      announcements: const [],
      readIds: const {},
      readiness: null,
      stipend: breakdown,
      umk: umk,
      periodStart: periodStart,
      periodEnd: periodEnd,
      periodIndex: 1,
    );
  }

  Widget wrap(Widget child) => MaterialApp(
        theme: AppTheme.dark,
        home: Scaffold(body: child),
      );

  /// Layar uji dibuat tinggi supaya seluruh isi halaman ikut dibangun, karena
  /// daftar yang panjang hanya membangun bagian yang terlihat.
  Future<void> pumpPage(WidgetTester tester, Widget child) async {
    tester.view.physicalSize = const Size(1200, 3600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(wrap(child));
    await tester.pumpAndSettle();
  }

  testWidgets('tanpa UMK, hitungan hari kerja tetap tampil', (tester) async {
    await pumpPage(
      tester,
      UangSakuPage(state: buildState(umk: null, regencyName: 'KABUPATEN LAIN')),
    );

    expect(find.text('UMK belum diatur'), findsOneWidget);
    expect(find.textContaining('0 dari 0 hari kerja'), findsNothing);

    // Penghitung periode dan rincian harus tetap berisi tanpa acuan upah.
    expect(find.textContaining('5 dari 22 hari kerja periode ini'), findsOneWidget);
    expect(find.text('Hari kerja periode'), findsOneWidget);
    expect(find.text('22 hari'), findsWidgets);
  });

  testWidgets('tanpa UMK, angka uang tidak ditampilkan sebagai nol', (tester) async {
    await pumpPage(
      tester,
      UangSakuPage(state: buildState(umk: null, regencyName: 'KABUPATEN LAIN')),
    );

    // Nol akan terbaca sebagai hasil hitungan, padahal acuannya belum ada.
    expect(find.text('Rp0'), findsNothing);
    expect(find.text('Belum diatur'), findsWidgets);
  });

  testWidgets('dengan UMK, estimasi uang saku muncul', (tester) async {
    await pumpPage(
      tester,
      UangSakuPage(state: buildState(umk: 3000000, regencyName: 'KABUPATEN LAIN')),
    );

    expect(find.text('UMK belum diatur'), findsNothing);
    expect(find.textContaining('Rp'), findsWidgets);
    expect(find.textContaining('0 dari 0 hari kerja'), findsNothing);
  });

  testWidgets('beranda menandai uang saku belum diatur', (tester) async {
    final state = buildState(umk: null, regencyName: 'KABUPATEN LAIN');
    await pumpPage(tester, BerandaPage(data: state.view));

    expect(find.text('Belum diatur'), findsWidgets);
    expect(find.text('atur UMK di Akun'), findsWidgets);
  });
}
