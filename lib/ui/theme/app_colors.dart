import 'package:flutter/material.dart';

import '../../core/calc.dart' show PresenceStatus;

/// Palet **Harbor Metric Slate** untuk MonevKu.
///
/// Permukaan netral dingin dengan satu aksen merek teal-slate terpadu.
/// Warna semantik (hijau, kuning-amber, merah, biru) hanya dipakai di dalam
/// lencana status dan indikator kepatuhan — seluruh pasangan teks diuji >= 4.5:1
/// WCAG AA pada mode terang maupun gelap.
class AppColors {
  const AppColors._();

  // Mode terang (chalk-slate)
  static const bgLight = Color(0xFFF2F5F8);
  static const surfaceLight = Color(0xFFFFFFFF);
  static const surfaceMutedLight = Color(0xFFE6EDF2);
  static const outlineLight = Color(0xFFDCE4EC);
  static const outlineSubtleLight = Color(0xFFE7EEF4);
  static const textPrimaryLight = Color(0xFF102027);
  static const textSecondaryLight = Color(0xFF4B616E);

  // Mode gelap (matte graphite)
  static const bgDark = Color(0xFF0F1318);
  static const surfaceDark = Color(0xFF171D24);
  static const surfaceMutedDark = Color(0xFF1F2731);
  static const outlineDark = Color(0xFF253240);
  static const outlineSubtleDark = Color(0xFF1E2833);
  static const textPrimaryDark = Color(0xFFEDF2F7);
  static const textSecondaryDark = Color(0xFF8FA1B5);

  // Aksen merek terpadu: Harbor Teal-Blue
  static const actionLight = Color(0xFF0B6E7F);
  static const actionContainerLight = Color(0xFFDCF0F4);
  static const onActionContainerLight = Color(0xFF084955);

  static const actionDark = Color(0xFF59C3D6);
  static const onActionDark = Color(0xFF05252C);
  static const actionContainerDark = Color(0xFF133942);
  static const onActionContainerDark = Color(0xFFB9EEF7);
}

/// Warna status semantik terkarantina. Semua pasangan foreground di atas
/// `surface` maupun `*Tint` memenuhi kontras WCAG AA (>= 4.5:1).
@immutable
class StatusPalette extends ThemeExtension<StatusPalette> {
  const StatusPalette({
    required this.success,
    required this.warning,
    required this.danger,
    required this.info,
    required this.neutral,
    required this.successTint,
    required this.warningTint,
    required this.dangerTint,
    required this.infoTint,
    required this.neutralTint,
    required this.successBorder,
    required this.warningBorder,
    required this.dangerBorder,
    required this.infoBorder,
    required this.neutralBorder,
  });

  final Color success;
  final Color warning;
  final Color danger;
  final Color info;
  final Color neutral;
  final Color successTint;
  final Color warningTint;
  final Color dangerTint;
  final Color infoTint;
  final Color neutralTint;
  final Color successBorder;
  final Color warningBorder;
  final Color dangerBorder;
  final Color infoBorder;
  final Color neutralBorder;

  static const light = StatusPalette(
    success: Color(0xFF0E6245),
    warning: Color(0xFF8A4B00),
    danger: Color(0xFFB42318),
    info: Color(0xFF15538A),
    neutral: Color(0xFF4A5E6A),
    successTint: Color(0xFFE2F5EC),
    warningTint: Color(0xFFFEF3C7),
    dangerTint: Color(0xFFFEE4E2),
    infoTint: Color(0xFFE4F0FB),
    neutralTint: Color(0xFFE9EFF4),
    successBorder: Color(0xFFB8E3CF),
    warningBorder: Color(0xFFF3D58D),
    dangerBorder: Color(0xFFF7BEB9),
    infoBorder: Color(0xFFBFD9F5),
    neutralBorder: Color(0xFFD4DEE6),
  );

  static const dark = StatusPalette(
    success: Color(0xFF4ADE9B),
    warning: Color(0xFFFBBF24),
    danger: Color(0xFFF87171),
    info: Color(0xFF7CC4FA),
    neutral: Color(0xFF94A6B8),
    successTint: Color(0xFF112E24),
    warningTint: Color(0xFF2D2311),
    dangerTint: Color(0xFF34181A),
    infoTint: Color(0xFF142638),
    neutralTint: Color(0xFF202933),
    successBorder: Color(0xFF1E4D3C),
    warningBorder: Color(0xFF4F3C1A),
    dangerBorder: Color(0xFF5A2529),
    infoBorder: Color(0xFF23415E),
    neutralBorder: Color(0xFF2E3B4A),
  );

  @override
  StatusPalette copyWith({
    Color? success,
    Color? warning,
    Color? danger,
    Color? info,
    Color? neutral,
    Color? successTint,
    Color? warningTint,
    Color? dangerTint,
    Color? infoTint,
    Color? neutralTint,
    Color? successBorder,
    Color? warningBorder,
    Color? dangerBorder,
    Color? infoBorder,
    Color? neutralBorder,
  }) {
    return StatusPalette(
      success: success ?? this.success,
      warning: warning ?? this.warning,
      danger: danger ?? this.danger,
      info: info ?? this.info,
      neutral: neutral ?? this.neutral,
      successTint: successTint ?? this.successTint,
      warningTint: warningTint ?? this.warningTint,
      dangerTint: dangerTint ?? this.dangerTint,
      infoTint: infoTint ?? this.infoTint,
      neutralTint: neutralTint ?? this.neutralTint,
      successBorder: successBorder ?? this.successBorder,
      warningBorder: warningBorder ?? this.warningBorder,
      dangerBorder: dangerBorder ?? this.dangerBorder,
      infoBorder: infoBorder ?? this.infoBorder,
      neutralBorder: neutralBorder ?? this.neutralBorder,
    );
  }

  @override
  StatusPalette lerp(covariant StatusPalette? other, double t) {
    if (other == null) return this;
    return StatusPalette(
      success: Color.lerp(success, other.success, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      info: Color.lerp(info, other.info, t)!,
      neutral: Color.lerp(neutral, other.neutral, t)!,
      successTint: Color.lerp(successTint, other.successTint, t)!,
      warningTint: Color.lerp(warningTint, other.warningTint, t)!,
      dangerTint: Color.lerp(dangerTint, other.dangerTint, t)!,
      infoTint: Color.lerp(infoTint, other.infoTint, t)!,
      neutralTint: Color.lerp(neutralTint, other.neutralTint, t)!,
      successBorder: Color.lerp(successBorder, other.successBorder, t)!,
      warningBorder: Color.lerp(warningBorder, other.warningBorder, t)!,
      dangerBorder: Color.lerp(dangerBorder, other.dangerBorder, t)!,
      infoBorder: Color.lerp(infoBorder, other.infoBorder, t)!,
      neutralBorder: Color.lerp(neutralBorder, other.neutralBorder, t)!,
    );
  }
}

typedef PresenceVisual = ({
  Color? background,
  Color foreground,
  Color accent,
  Color border,
  IconData icon,
  String symbol,
  String label,
});

extension StatusPaletteX on BuildContext {
  StatusPalette get status => Theme.of(this).extension<StatusPalette>()!;

  /// Visual lengkap (warna, border, ikon, simbol) untuk 8 status resmi
  /// MagangHub — seluruh warna teks memenuhi WCAG AA >= 4.5:1.
  PresenceVisual presenceVisual(PresenceStatus presence) {
    final s = status;
    final scheme = Theme.of(this).colorScheme;

    return switch (presence) {
      PresenceStatus.hadirDisetujui => (
          background: s.successTint,
          foreground: s.success,
          accent: s.success,
          border: s.successBorder,
          icon: Icons.check_rounded,
          symbol: presence.symbol,
          label: presence.label,
        ),
      PresenceStatus.izinDisetujui => (
          background: s.successTint,
          foreground: s.success,
          accent: s.success,
          border: s.successBorder,
          icon: Icons.remove_rounded,
          symbol: presence.symbol,
          label: presence.label,
        ),
      PresenceStatus.tidakHadir => (
          background: s.dangerTint,
          foreground: s.danger,
          accent: s.danger,
          border: s.dangerBorder,
          icon: Icons.circle,
          symbol: presence.symbol,
          label: presence.label,
        ),
      PresenceStatus.kehadiranDitolak => (
          background: s.dangerTint,
          foreground: s.danger,
          accent: s.danger,
          border: s.dangerBorder,
          icon: Icons.close_rounded,
          symbol: presence.symbol,
          label: presence.label,
        ),
      PresenceStatus.perluTindakanAnda => (
          background: s.warningTint,
          foreground: s.warning,
          accent: s.warning,
          border: s.warningBorder,
          icon: Icons.warning_amber_rounded,
          symbol: presence.symbol,
          label: presence.label,
        ),
      PresenceStatus.menungguMentor => (
          background: s.infoTint,
          foreground: s.info,
          accent: s.info,
          border: s.infoBorder,
          icon: Icons.schedule_rounded,
          symbol: presence.symbol,
          label: presence.label,
        ),
      PresenceStatus.belumDiisi => (
          background: null,
          foreground: scheme.onSurfaceVariant,
          accent: s.neutral,
          border: scheme.outlineVariant,
          icon: Icons.radio_button_unchecked_rounded,
          symbol: presence.symbol,
          label: presence.label,
        ),
      PresenceStatus.hariLibur => (
          background: s.neutralTint,
          foreground: s.neutral,
          accent: s.neutral,
          border: s.neutralBorder,
          icon: Icons.event_busy_rounded,
          symbol: presence.symbol,
          label: presence.label,
        ),
    };
  }
}
