import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monevku/core/calc.dart';
import 'package:monevku/ui/theme/app_colors.dart';
import 'package:monevku/ui/theme/app_theme.dart';

/// Memastikan warna semantik 8 status kehadiran resmi di mode terang & gelap.
void main() {
  Future<PresenceVisual Function(PresenceStatus)> pumpVisual(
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
    return (status) => captured.presenceVisual(status);
  }

  testWidgets('mode terang memakai warna status Harbor Metric Slate yang tepat',
      (tester) async {
    final visual = await pumpVisual(tester, AppTheme.light);
    const s = StatusPalette.light;

    expect(visual(PresenceStatus.hadirDisetujui).accent, s.success);
    expect(visual(PresenceStatus.izinDisetujui).accent, s.success);
    expect(visual(PresenceStatus.menungguMentor).accent, s.info);
    expect(visual(PresenceStatus.perluTindakanAnda).accent, s.warning);
    expect(visual(PresenceStatus.tidakHadir).accent, s.danger);
    expect(visual(PresenceStatus.kehadiranDitolak).accent, s.danger);
    expect(visual(PresenceStatus.hariLibur).background, s.neutralTint);
    expect(visual(PresenceStatus.belumDiisi).background, isNull);
  });

  testWidgets('menunggu mentor tidak pernah memakai warna hijau disetujui',
      (tester) async {
    final visual = await pumpVisual(tester, AppTheme.light);
    final pending = visual(PresenceStatus.menungguMentor);
    final approved = visual(PresenceStatus.hadirDisetujui);
    expect(pending.background, isNot(approved.background));
    expect(pending.foreground, isNot(approved.foreground));
  });

  testWidgets('mode gelap memakai palet status gelap yang tepat', (tester) async {
    final visual = await pumpVisual(tester, AppTheme.dark);
    const s = StatusPalette.dark;

    expect(visual(PresenceStatus.hadirDisetujui).accent, s.success);
    expect(visual(PresenceStatus.izinDisetujui).accent, s.success);
    expect(visual(PresenceStatus.menungguMentor).accent, s.info);
    expect(visual(PresenceStatus.perluTindakanAnda).accent, s.warning);
    expect(visual(PresenceStatus.kehadiranDitolak).accent, s.danger);
  });
}
