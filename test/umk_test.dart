import 'package:flutter_test/flutter_test.dart';
import 'package:monevku/core/calc.dart';

void main() {
  group('acuan UMK bawaan', () {
    test('peserta di DKI Jakarta mendapat UMP Jakarta, bukan null', () {
      final area = UmkDefaults.lookup(code: '3171');
      expect(area, isNotNull);
      expect(area!.amount, 5729876);
      expect(area.name, 'Provinsi DKI Jakarta');
    });

    test('semua kota administratif Jakarta memakai acuan yang sama', () {
      for (final code in ['3171', '3172', '3173', '3174', '3175']) {
        expect(UmkDefaults.lookup(code: code)?.amount, 5729876, reason: code);
      }
    });

    test('kota yang punya UMK sendiri memakai nilai kotanya', () {
      expect(UmkDefaults.lookup(code: '3271')?.amount, UmkDefaults.kotaBogorAmount);
      expect(UmkDefaults.lookup(code: '3276')?.amount, 5522662);
    });

    test('kabupaten tanpa UMK memakai UMP provinsinya', () {
      final area = UmkDefaults.lookup(code: '3301');
      expect(area?.name, 'Provinsi Jawa Tengah');
      expect(area?.amount, 2327386);
    });

    test('kode wilayah asing tetap null supaya bisa diisi manual', () {
      expect(UmkDefaults.lookup(code: '9999'), isNull);
    });

    test('kode wilayah kosong ditebak akurat dari nama wilayah tanpa tertukar', () {
      expect(
        UmkDefaults.lookup(regencyName: 'KOTA JAKARTA SELATAN')?.amount,
        5729876,
      );
      expect(UmkDefaults.lookup(regencyName: 'Kota Surabaya')?.amount, 5288796);
      expect(
        UmkDefaults.lookup(regencyName: 'Kota Tangerang Selatan')?.amount,
        5247870,
      );
      expect(
        UmkDefaults.lookup(regencyName: 'Kabupaten Bekasi')?.amount,
        5938885,
      );
      expect(
        UmkDefaults.lookup(regencyName: 'Kabupaten Bogor')?.amount,
        2317601,
      );
      expect(
        UmkDefaults.lookup(regencyName: 'Kota Bogor')?.amount,
        5437203,
      );
    });

    test('kode provinsi dipakai kalau kode kabupaten/kota kosong', () {
      expect(
        UmkDefaults.lookup(code: null, provinceCode: '31')?.amount,
        5729876,
      );
    });

    test('wilayah yang tidak dikenali tidak ditebak sembarangan', () {
      expect(UmkDefaults.lookup(regencyName: 'KABUPATEN TIDAK DIKENAL'), isNull);
    });
  });

  group('pemilihan acuan', () {
    test('isian manual mengalahkan bawaan wilayah', () {
      expect(
        UmkDefaults.resolve(manual: 3000000, code: '3171'),
        3000000,
      );
    });

    test('bawaan wilayah dipakai kalau belum ada isian manual', () {
      expect(UmkDefaults.resolve(manual: null, code: '3171'), 5729876);
    });

    test('nilai nol dianggap belum diisi', () {
      expect(UmkDefaults.resolve(manual: 0, code: '3271'), UmkDefaults.kotaBogorAmount);
    });

    test('keterangan sumber menyebut wilayah dan tahun', () {
      expect(
        UmkDefaults.sourceLabel(manual: null, code: '3171'),
        'Provinsi DKI Jakarta 2026',
      );
      expect(
        UmkDefaults.sourceLabel(manual: null, code: '3271'),
        'Kota Bogor 2026',
      );
      expect(
        UmkDefaults.sourceLabel(manual: 3000000, code: '3171'),
        'Diisi manual',
      );
    });

    test('tabel bawaan ditandai kedaluwarsa setelah tahunnya lewat', () {
      expect(UmkDefaults.isStale(DateTime(2026, 12, 31)), isFalse);
      expect(UmkDefaults.isStale(DateTime(2027, 1, 1)), isTrue);
    });
  });

  group('hitungan periode tanpa acuan UMK', () {
    final periodStart = DateTime(2026, 9, 21);
    final periodEnd = DateTime(2026, 10, 20);
    final today = DateTime(2026, 9, 26);
    const offWeekdays = {DateTime.saturday, DateTime.sunday};

    final attendance = [
      for (final day in [22, 23, 24, 25])
        AttendanceDay(
          date: DateTime(2026, 9, day),
          kind: DayKind.present,
          approved: true,
        ),
    ];

    StipendBreakdown compute(int? umk) => StipendCalculator.compute(
          umk: umk,
          periodStart: periodStart,
          periodEnd: periodEnd,
          today: today,
          offWeekdays: offWeekdays,
          holidays: const {},
          attendance: attendance,
        );

    test('jumlah hari kerja tetap terhitung walau UMK belum diatur', () {
      final breakdown = compute(null);
      expect(breakdown.workdaysInPeriod, greaterThan(0));
      expect(breakdown.workdaysElapsed, greaterThan(0));
      expect(breakdown.presentDays, 4);
    });

    test('angka uang bernilai nol saat UMK belum diatur', () {
      final breakdown = compute(null);
      expect(breakdown.realized, 0);
      expect(breakdown.projection, 0);
      expect(breakdown.dailyRate, 0);
    });

    test('angka uang terisi setelah UMK diatur', () {
      final breakdown = compute(UmkDefaults.kotaBogorAmount);
      expect(breakdown.realized, greaterThan(0));
      expect(breakdown.projection, greaterThan(0));
      expect(breakdown.presentDays, 4);
    });

    test('hitungan hari tidak berubah oleh ada atau tidaknya UMK', () {
      final tanpaUmk = compute(null);
      final denganUmk = compute(UmkDefaults.kotaBogorAmount);
      expect(tanpaUmk.workdaysInPeriod, denganUmk.workdaysInPeriod);
      expect(tanpaUmk.workdaysElapsed, denganUmk.workdaysElapsed);
      expect(tanpaUmk.presentDays, denganUmk.presentDays);
    });
  });
}
