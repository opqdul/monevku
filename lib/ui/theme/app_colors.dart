import 'package:flutter/material.dart';

import '../../core/calc.dart' show CalendarTone, PresenceStatus;

/// Palet pastel cerah.
///
/// Aturan: pastel hanya untuk latar. Teks di atas pastel selalu versi gelap dari
/// hue yang sama, bukan hitam pekat, supaya harmonis dan tetap kontras.
class AppColors {
  const AppColors._();

  // Mode terang
  static const bgLight = Color(0xFFFFF9F6);
  static const surfaceLight = Color(0xFFFFFFFF);
  static const surfaceMutedLight = Color(0xFFF3EDEA);
  static const outlineLight = Color(0xFFEFE6E1);
  static const textPrimaryLight = Color(0xFF1F1B18);
  static const textSecondaryLight = Color(0xFF6B6470);

  // Mode gelap
  static const bgDark = Color(0xFF12100F);
  static const surfaceDark = Color(0xFF1C1917);
  static const surfaceMutedDark = Color(0xFF26221F);
  static const outlineDark = Color(0xFF332E2A);
  static const textPrimaryDark = Color(0xFFF3EFEC);
  static const textSecondaryDark = Color(0xFFA8A0A8);

  // Aksi
  static const actionLight = Color(0xFF4F46E5);
  static const actionDark = Color(0xFFA5B4FC);
}

/// Warna blok pastel untuk tiap fungsi, dipakai konsisten di semua layar.
@immutable
class PastelPalette extends ThemeExtension<PastelPalette> {
  const PastelPalette({
    required this.heroFrom,
    required this.heroTo,
    required this.onHero,
    required this.mint,
    required this.onMint,
    required this.mango,
    required this.onMango,
    required this.lilac,
    required this.onLilac,
    required this.pink,
    required this.onPink,
    required this.softDanger,
    required this.onSoftDanger,
    required this.neutral,
    required this.onNeutral,
  });

  final Color heroFrom;
  final Color heroTo;
  final Color onHero;
  final Color mint;
  final Color onMint;
  final Color mango;
  final Color onMango;
  final Color lilac;
  final Color onLilac;
  final Color pink;
  final Color onPink;
  final Color softDanger;
  final Color onSoftDanger;
  final Color neutral;
  final Color onNeutral;

  static const light = PastelPalette(
    heroFrom: Color(0xFFFFE8F0),
    heroTo: Color(0xFFE6F7FF),
    onHero: Color(0xFF3A2A3F),
    mint: Color(0xFFDFF7F1),
    onMint: Color(0xFF0F5C4C),
    mango: Color(0xFFFFF1D8),
    onMango: Color(0xFF8A5A12),
    lilac: Color(0xFFE9E5FF),
    onLilac: Color(0xFF3B2E8C),
    pink: Color(0xFFFFE4EC),
    onPink: Color(0xFF8C2F52),
    softDanger: Color(0xFFFFE3E3),
    onSoftDanger: Color(0xFF8C2F2F),
    neutral: Color(0xFFF3EDEA),
    onNeutral: Color(0xFF6B6470),
  );

  static const dark = PastelPalette(
    heroFrom: Color(0xFF3A2333),
    heroTo: Color(0xFF1E2C42),
    onHero: Color(0xFFF6E9F0),
    mint: Color(0xFF123A34),
    onMint: Color(0xFF9BE7D2),
    mango: Color(0xFF3A2C12),
    onMango: Color(0xFFF2CE8A),
    lilac: Color(0xFF241F45),
    onLilac: Color(0xFFC4BCF5),
    pink: Color(0xFF3A1B28),
    onPink: Color(0xFFF5B8CB),
    softDanger: Color(0xFF3A1A1A),
    onSoftDanger: Color(0xFFF5B5B5),
    neutral: Color(0xFF26221F),
    onNeutral: Color(0xFFA8A0A8),
  );

  @override
  PastelPalette copyWith({
    Color? heroFrom,
    Color? heroTo,
    Color? onHero,
    Color? mint,
    Color? onMint,
    Color? mango,
    Color? onMango,
    Color? lilac,
    Color? onLilac,
    Color? pink,
    Color? onPink,
    Color? softDanger,
    Color? onSoftDanger,
    Color? neutral,
    Color? onNeutral,
  }) {
    return PastelPalette(
      heroFrom: heroFrom ?? this.heroFrom,
      heroTo: heroTo ?? this.heroTo,
      onHero: onHero ?? this.onHero,
      mint: mint ?? this.mint,
      onMint: onMint ?? this.onMint,
      mango: mango ?? this.mango,
      onMango: onMango ?? this.onMango,
      lilac: lilac ?? this.lilac,
      onLilac: onLilac ?? this.onLilac,
      pink: pink ?? this.pink,
      onPink: onPink ?? this.onPink,
      softDanger: softDanger ?? this.softDanger,
      onSoftDanger: onSoftDanger ?? this.onSoftDanger,
      neutral: neutral ?? this.neutral,
      onNeutral: onNeutral ?? this.onNeutral,
    );
  }

  @override
  PastelPalette lerp(covariant PastelPalette? other, double t) {
    if (other == null) return this;
    return PastelPalette(
      heroFrom: Color.lerp(heroFrom, other.heroFrom, t)!,
      heroTo: Color.lerp(heroTo, other.heroTo, t)!,
      onHero: Color.lerp(onHero, other.onHero, t)!,
      mint: Color.lerp(mint, other.mint, t)!,
      onMint: Color.lerp(onMint, other.onMint, t)!,
      mango: Color.lerp(mango, other.mango, t)!,
      onMango: Color.lerp(onMango, other.onMango, t)!,
      lilac: Color.lerp(lilac, other.lilac, t)!,
      onLilac: Color.lerp(onLilac, other.onLilac, t)!,
      pink: Color.lerp(pink, other.pink, t)!,
      onPink: Color.lerp(onPink, other.onPink, t)!,
      softDanger: Color.lerp(softDanger, other.softDanger, t)!,
      onSoftDanger: Color.lerp(onSoftDanger, other.onSoftDanger, t)!,
      neutral: Color.lerp(neutral, other.neutral, t)!,
      onNeutral: Color.lerp(onNeutral, other.onNeutral, t)!,
    );
  }
}

extension PastelPaletteX on BuildContext {
  PastelPalette get pastel => Theme.of(this).extension<PastelPalette>()!;

  /// Warna lingkaran tanggal di kalender riwayat.
  ///
  /// Hijau hanya untuk kehadiran yang sudah disetujui mentor. Kehadiran yang
  /// masih menunggu review memakai kuning, dan yang ditolak memakai merah.
  ({Color? background, Color foreground}) calendarColors(CalendarTone tone) {
    final palette = pastel;
    final scheme = Theme.of(this).colorScheme;
    return switch (tone) {
      CalendarTone.approved => (background: palette.mint, foreground: palette.onMint),
      CalendarTone.pending => (background: palette.mango, foreground: palette.onMango),
      CalendarTone.leave => (background: palette.pink, foreground: palette.onPink),
      CalendarTone.missed => (
          background: palette.softDanger,
          foreground: palette.onSoftDanger
        ),
      CalendarTone.rejected => (
          background: palette.softDanger,
          foreground: palette.onSoftDanger
        ),
      CalendarTone.needAction => (
          background: palette.mango,
          foreground: palette.onMango
        ),
      CalendarTone.off => (background: palette.neutral, foreground: palette.onNeutral),
      CalendarTone.upcoming => (
          background: null,
          foreground: scheme.onSurfaceVariant
        ),
    };
  }

  /// Visual lengkap (warna, ikon, simbol) untuk 8 status kehadiran MagangHub.
  ({Color? background, Color foreground, Color accent, IconData icon, String symbol, String label})
      presenceVisual(PresenceStatus status) {
    final palette = pastel;
    final scheme = Theme.of(this).colorScheme;
    final isDark = Theme.of(this).brightness == Brightness.dark;

    final greenAccent = isDark ? const Color(0xFF34D399) : const Color(0xFF059669);
    final pinkAccent = isDark ? const Color(0xFFF472B6) : const Color(0xFFDB2777);
    final redAccent = isDark ? const Color(0xFFF87171) : const Color(0xFFDC2626);
    final orangeAccent = isDark ? const Color(0xFFFBBF24) : const Color(0xFFD97706);
    final blueAccent = isDark ? const Color(0xFF60A5FA) : const Color(0xFF2563EB);
    final slateAccent = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final darkSquareAccent = isDark ? const Color(0xFFE2E8F0) : const Color(0xFF1E293B);

    return switch (status) {
      PresenceStatus.hadirDisetujui => (
          background: palette.mint,
          foreground: palette.onMint,
          accent: greenAccent,
          icon: Icons.check_rounded,
          symbol: '✔',
          label: status.label,
        ),
      PresenceStatus.izinDisetujui => (
          background: palette.pink,
          foreground: palette.onPink,
          accent: pinkAccent,
          icon: Icons.remove_rounded,
          symbol: '—',
          label: status.label,
        ),
      PresenceStatus.tidakHadir => (
          background: palette.softDanger,
          foreground: palette.onSoftDanger,
          accent: redAccent,
          icon: Icons.circle,
          symbol: '●',
          label: status.label,
        ),
      PresenceStatus.kehadiranDitolak => (
          background: palette.softDanger,
          foreground: palette.onSoftDanger,
          accent: redAccent,
          icon: Icons.close_rounded,
          symbol: '✖',
          label: status.label,
        ),
      PresenceStatus.perluTindakanAnda => (
          background: palette.mango,
          foreground: palette.onMango,
          accent: orangeAccent,
          icon: Icons.change_history_rounded,
          symbol: '▲',
          label: status.label,
        ),
      PresenceStatus.menungguMentor => (
          background: palette.lilac,
          foreground: palette.onLilac,
          accent: blueAccent,
          icon: Icons.diamond_rounded,
          symbol: '◆',
          label: status.label,
        ),
      PresenceStatus.belumDiisi => (
          background: null,
          foreground: scheme.onSurfaceVariant,
          accent: slateAccent,
          icon: Icons.radio_button_unchecked_rounded,
          symbol: '○',
          label: status.label,
        ),
      PresenceStatus.hariLibur => (
          background: palette.neutral,
          foreground: palette.onNeutral,
          accent: darkSquareAccent,
          icon: Icons.square_rounded,
          symbol: '■',
          label: status.label,
        ),
    };
  }
}

/// Warna status. Selalu berupa teks berwarna di atas latar netral atau pastel muda,
/// memakai hue yang sama dengan palet pastel supaya konsisten.
@immutable
class StatusPalette extends ThemeExtension<StatusPalette> {
  const StatusPalette({
    required this.success,
    required this.warning,
    required this.danger,
    required this.neutral,
    required this.successTint,
    required this.warningTint,
    required this.dangerTint,
    required this.neutralTint,
  });

  final Color success;
  final Color warning;
  final Color danger;
  final Color neutral;
  final Color successTint;
  final Color warningTint;
  final Color dangerTint;
  final Color neutralTint;

  static const light = StatusPalette(
    success: Color(0xFF0F5C4C),
    warning: Color(0xFF8A5A12),
    danger: Color(0xFF8C2F2F),
    neutral: Color(0xFF6B6470),
    successTint: Color(0xFFDFF7F1),
    warningTint: Color(0xFFFFF1D8),
    dangerTint: Color(0xFFFFE3E3),
    neutralTint: Color(0xFFF3EDEA),
  );

  static const dark = StatusPalette(
    success: Color(0xFF9BE7D2),
    warning: Color(0xFFF2CE8A),
    danger: Color(0xFFF5B5B5),
    neutral: Color(0xFFA8A0A8),
    successTint: Color(0xFF123A34),
    warningTint: Color(0xFF3A2C12),
    dangerTint: Color(0xFF3A1A1A),
    neutralTint: Color(0xFF26221F),
  );

  @override
  StatusPalette copyWith({
    Color? success,
    Color? warning,
    Color? danger,
    Color? neutral,
    Color? successTint,
    Color? warningTint,
    Color? dangerTint,
    Color? neutralTint,
  }) {
    return StatusPalette(
      success: success ?? this.success,
      warning: warning ?? this.warning,
      danger: danger ?? this.danger,
      neutral: neutral ?? this.neutral,
      successTint: successTint ?? this.successTint,
      warningTint: warningTint ?? this.warningTint,
      dangerTint: dangerTint ?? this.dangerTint,
      neutralTint: neutralTint ?? this.neutralTint,
    );
  }

  @override
  StatusPalette lerp(covariant StatusPalette? other, double t) {
    if (other == null) return this;
    return StatusPalette(
      success: Color.lerp(success, other.success, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      neutral: Color.lerp(neutral, other.neutral, t)!,
      successTint: Color.lerp(successTint, other.successTint, t)!,
      warningTint: Color.lerp(warningTint, other.warningTint, t)!,
      dangerTint: Color.lerp(dangerTint, other.dangerTint, t)!,
      neutralTint: Color.lerp(neutralTint, other.neutralTint, t)!,
    );
  }
}

extension StatusPaletteX on BuildContext {
  StatusPalette get status => Theme.of(this).extension<StatusPalette>()!;
}
