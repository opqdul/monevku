import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:monevku/core/calc.dart';
import 'package:monevku/data/models.dart';
import 'package:monevku/providers.dart';
import 'package:monevku/ui/pages/beranda_page.dart';
import 'package:monevku/ui/pages/other_pages.dart';
import 'package:monevku/ui/theme/app_theme.dart';

/// Meniru laporan wilayah tanpa acuan UMK: seluruh hitungan hari kerja tetap
/// tampil, dan angka uang tidak pernah ditampilkan sebagai Rp0.
void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID');
  });

  final periodStart = DateTime(2026, 9, 21);
  final periodEnd = DateTime(2026, 10, 20);
  final today = DateTime(2026, 9, 26);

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
      today: today,
      offWeekdays: const {DateTime.saturday, DateTime.sunday},
      holidays: const {},
      attendance: [
        for (final item in attendance)
          AttendanceDay(date: item.date, kind: DayKind.present, approved: true),
      ],
    );
    final period = PeriodInfo(index: 1, start: periodStart, end: periodEnd);

    return BerandaState(
      view: BerandaViewData(
        name: 'Peserta',
        unit: 'Unit',
        todayWib: today,
        logbookStatus: LogbookStatus.empty,
        countdown: const Duration(hours: 5),
        leaveUsed: 0,
        leaveQuota: 3,
        umk: umk,
        regencyName: regencyName,
        realized: breakdown.realized,
        pendingRealized: breakdown.pendingRealized,
        projection: breakdown.projection,
        presentDays: breakdown.presentDays,
        pendingDays: breakdown.pendingPayableDays,
        paidDays: breakdown.approvedPayableDays,
        approvedPercent: breakdown.approvedPercent,
        notReportedDays: breakdown.missingDays,
        workdaysElapsed: breakdown.workdaysElapsed,
        workdaysTotal: breakdown.workdaysInPeriod,
        periodIndex: 1,
        totalPeriods: 6,
        periodStart: periodStart,
        periodEnd: periodEnd,
        unreadAnnouncements: 0,
      ),
      profile: const Profile(
        id: 'x',
        name: 'Peserta',
        regencyName: 'KABUPATEN LAIN',
      ),
      attendance: attendance,
      logs: const [],
      holidays: const [],
      announcements: const [],
      readIds: const {},
      claim: null,
      readiness: null,
      stipend: breakdown,
      umk: umk,
      periodStart: periodStart,
      periodEnd: periodEnd,
      periodIndex: 1,
      allPeriods: [period],
      todayWib: today,
      workdayTicks: const [],
    );
  }

  Widget wrap(Widget child) => ProviderScope(
        child: MaterialApp(
          theme: AppTheme.dark,
          home: Scaffold(body: child),
        ),
      );

  Future<void> pumpPage(WidgetTester tester, Widget child) async {
    tester.view.physicalSize = const Size(1200, 3600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(wrap(child));
    await tester.pumpAndSettle();
  }

  testWidgets('tanpa UMK, hitungan hari kerja tetap tampil dengan tombol atur UMK',
      (tester) async {
    await pumpPage(
      tester,
      UangSakuPage(state: buildState(umk: null, regencyName: 'KABUPATEN LAIN')),
    );

    expect(find.text('UMK belum diatur'), findsOneWidget);
    expect(find.text('Atur UMK sekarang'), findsOneWidget);
    expect(find.textContaining('5 dari 22 hari'), findsOneWidget);
    expect(find.text('Hari kerja periode'), findsOneWidget);
    expect(find.text('22 hari'), findsWidgets);
  });

  testWidgets('tanpa UMK, angka uang tidak ditampilkan sebagai Rp0',
      (tester) async {
    await pumpPage(
      tester,
      UangSakuPage(state: buildState(umk: null, regencyName: 'KABUPATEN LAIN')),
    );

    expect(find.text('Rp0'), findsNothing);
    expect(find.text('Belum diatur'), findsWidgets);
  });

  testWidgets('dengan UMK, estimasi uang saku muncul', (tester) async {
    await pumpPage(
      tester,
      UangSakuPage(
        state: buildState(umk: 3000000, regencyName: 'KABUPATEN LAIN'),
      ),
    );

    expect(find.text('UMK belum diatur'), findsNothing);
    expect(find.textContaining('Rp'), findsWidgets);
  });

  testWidgets('beranda menandai UMK belum diatur tanpa menampilkan Rp0',
      (tester) async {
    final state = buildState(umk: null, regencyName: 'KABUPATEN LAIN');
    await pumpPage(tester, BerandaPage(data: state.view));

    expect(find.text('Acuan UMK belum diatur'), findsOneWidget);
    expect(find.text('Rp0'), findsNothing);
  });
}
