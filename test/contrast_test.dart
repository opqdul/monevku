import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monevku/ui/theme/app_colors.dart';

/// Menghitung rasio kontras WCAG 2.1 antara dua warna.
double contrastRatio(Color a, Color b) {
  final first = _relativeLuminance(a);
  final second = _relativeLuminance(b);
  final lighter = max(first, second);
  final darker = min(first, second);
  return (lighter + 0.05) / (darker + 0.05);
}

double _relativeLuminance(Color color) {
  double channel(double value) => value <= 0.03928
      ? value / 12.92
      : pow((value + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * channel(color.r) +
      0.7152 * channel(color.g) +
      0.0722 * channel(color.b);
}

void main() {
  const minimumNormalText = 4.5;

  group('kontras Harbor Metric Slate mode terang', () {
    const s = StatusPalette.light;

    final pairs = <String, (Color, Color)>{
      'teks utama di latar': (AppColors.textPrimaryLight, AppColors.bgLight),
      'teks utama di kartu': (AppColors.textPrimaryLight, AppColors.surfaceLight),
      'teks sekunder di latar': (AppColors.textSecondaryLight, AppColors.bgLight),
      'teks sekunder di kartu':
          (AppColors.textSecondaryLight, AppColors.surfaceLight),
      'tombol utama': (Colors.white, AppColors.actionLight),
      'teks container primer':
          (AppColors.onActionContainerLight, AppColors.actionContainerLight),
      'aksen di kartu putih': (AppColors.actionLight, AppColors.surfaceLight),
      'status sukses di tint': (s.success, s.successTint),
      'status sukses di kartu': (s.success, AppColors.surfaceLight),
      'status warning di tint': (s.warning, s.warningTint),
      'status warning di kartu': (s.warning, AppColors.surfaceLight),
      'status bahaya di tint': (s.danger, s.dangerTint),
      'status bahaya di kartu': (s.danger, AppColors.surfaceLight),
      'status info di tint': (s.info, s.infoTint),
      'status info di kartu': (s.info, AppColors.surfaceLight),
      'status netral di tint': (s.neutral, s.neutralTint),
      'status netral di kartu': (s.neutral, AppColors.surfaceLight),
    };

    pairs.forEach((name, pair) {
      test(name, () {
        final ratio = contrastRatio(pair.$1, pair.$2);
        expect(
          ratio,
          greaterThanOrEqualTo(minimumNormalText),
          reason: '$name hanya ${ratio.toStringAsFixed(2)}, minimal $minimumNormalText',
        );
      });
    });
  });

  group('kontras Harbor Metric Slate mode gelap', () {
    const s = StatusPalette.dark;

    final pairs = <String, (Color, Color)>{
      'teks utama di latar': (AppColors.textPrimaryDark, AppColors.bgDark),
      'teks utama di kartu': (AppColors.textPrimaryDark, AppColors.surfaceDark),
      'teks sekunder di latar': (AppColors.textSecondaryDark, AppColors.bgDark),
      'teks sekunder di kartu':
          (AppColors.textSecondaryDark, AppColors.surfaceDark),
      'tombol utama': (AppColors.onActionDark, AppColors.actionDark),
      'teks container primer':
          (AppColors.onActionContainerDark, AppColors.actionContainerDark),
      'aksen di kartu gelap': (AppColors.actionDark, AppColors.surfaceDark),
      'status sukses di tint': (s.success, s.successTint),
      'status sukses di kartu': (s.success, AppColors.surfaceDark),
      'status warning di tint': (s.warning, s.warningTint),
      'status warning di kartu': (s.warning, AppColors.surfaceDark),
      'status bahaya di tint': (s.danger, s.dangerTint),
      'status bahaya di kartu': (s.danger, AppColors.surfaceDark),
      'status info di tint': (s.info, s.infoTint),
      'status info di kartu': (s.info, AppColors.surfaceDark),
      'status netral di tint': (s.neutral, s.neutralTint),
      'status netral di kartu': (s.neutral, AppColors.surfaceDark),
    };

    pairs.forEach((name, pair) {
      test(name, () {
        final ratio = contrastRatio(pair.$1, pair.$2);
        expect(
          ratio,
          greaterThanOrEqualTo(minimumNormalText),
          reason: '$name hanya ${ratio.toStringAsFixed(2)}, minimal $minimumNormalText',
        );
      });
    });
  });
}
