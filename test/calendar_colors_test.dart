import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monevku/core/calc.dart';
import 'package:monevku/ui/theme/app_colors.dart';
import 'package:monevku/ui/theme/app_theme.dart';

/// Memastikan warna asli yang dipakai kalender, bukan hanya keputusan nadanya.
void main() {
  Future<({Color? background, Color foreground}) Function(CalendarTone)> pumpPalette(
    WidgetTester tester,
    ThemeData theme,
  ) async {
    late BuildContext captured;
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: Builder(
          builder: (context) {
            captured = context;
            return const SizedBox();
          },
        ),
      ),
    );
    return (tone) => captured.calendarColors(tone);
  }

  testWidgets('mode terang memakai palet pastel yang benar', (tester) async {
    final colors = await pumpPalette(tester, AppTheme.light);
    const pastel = PastelPalette.light;

    expect(colors(CalendarTone.approved).background, pastel.mint);
    expect(colors(CalendarTone.pending).background, pastel.mango);
    expect(colors(CalendarTone.leave).background, pastel.pink);
    expect(colors(CalendarTone.missed).background, pastel.softDanger);
    expect(colors(CalendarTone.off).background, pastel.neutral);
    expect(colors(CalendarTone.upcoming).background, isNull);
  });

  testWidgets('menunggu review tidak memakai warna hijau', (tester) async {
    final colors = await pumpPalette(tester, AppTheme.light);
    final pending = colors(CalendarTone.pending);
    final approved = colors(CalendarTone.approved);
    expect(pending.background, isNot(approved.background));
    expect(pending.foreground, isNot(approved.foreground));
  });

  testWidgets('mode gelap memakai palet pastel gelap', (tester) async {
    final colors = await pumpPalette(tester, AppTheme.dark);
    const pastel = PastelPalette.dark;

    expect(colors(CalendarTone.approved).background, pastel.mint);
    expect(colors(CalendarTone.pending).background, pastel.mango);
    expect(colors(CalendarTone.missed).background, pastel.softDanger);
  });
}
