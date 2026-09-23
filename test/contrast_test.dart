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
  double channel(double value) =>
      value <= 0.03928 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * channel(color.r) +
      0.7152 * channel(color.g) +
      0.0722 * channel(color.b);
}

void main() {
  const minimumNormalText = 4.5;
  const minimumLargeText = 3.0;

  group('kontras mode terang', () {
    const pastel = PastelPalette.light;
    const status = StatusPalette.light;

    final pairs = <String, (Color, Color, double)>{
      'teks utama di latar': (AppColors.textPrimaryLight, AppColors.bgLight, minimumNormalText),
      'teks utama di kartu': (AppColors.textPrimaryLight, AppColors.surfaceLight, minimumNormalText),
      'teks sekunder di latar':
          (AppColors.textSecondaryLight, AppColors.bgLight, minimumNormalText),
      'teks di kartu mint': (pastel.onMint, pastel.mint, minimumNormalText),
      'teks di kartu mango': (pastel.onMango, pastel.mango, minimumNormalText),
      'teks di kartu lilac': (pastel.onLilac, pastel.lilac, minimumNormalText),
      'teks di kartu pink': (pastel.onPink, pastel.pink, minimumNormalText),
      'teks di kartu merah pastel':
          (pastel.onSoftDanger, pastel.softDanger, minimumNormalText),
      'teks di kartu netral': (pastel.onNeutral, pastel.neutral, minimumNormalText),
      'teks di gradasi awal (besar)': (pastel.onHero, pastel.heroFrom, minimumLargeText),
      'teks di gradasi akhir (besar)': (pastel.onHero, pastel.heroTo, minimumLargeText),
      'tombol utama': (Colors.white, AppColors.actionLight, minimumNormalText),
      'status hijau di kartu': (status.success, pastel.mint, minimumNormalText),
      'status kuning di kartu': (status.warning, pastel.mango, minimumNormalText),
      'status merah di kartu': (status.danger, pastel.softDanger, minimumNormalText),
    };

    pairs.forEach((name, pair) {
      test(name, () {
        final ratio = contrastRatio(pair.$1, pair.$2);
        expect(
          ratio,
          greaterThanOrEqualTo(pair.$3),
          reason: '$name hanya $ratio, minimal ${pair.$3}',
        );
      });
    });
  });

  group('kontras mode gelap', () {
    const pastel = PastelPalette.dark;
    const status = StatusPalette.dark;

    final pairs = <String, (Color, Color, double)>{
      'teks utama di latar': (AppColors.textPrimaryDark, AppColors.bgDark, minimumNormalText),
      'teks utama di kartu': (AppColors.textPrimaryDark, AppColors.surfaceDark, minimumNormalText),
      'teks sekunder di latar':
          (AppColors.textSecondaryDark, AppColors.bgDark, minimumNormalText),
      'teks di kartu mint': (pastel.onMint, pastel.mint, minimumNormalText),
      'teks di kartu mango': (pastel.onMango, pastel.mango, minimumNormalText),
      'teks di kartu lilac': (pastel.onLilac, pastel.lilac, minimumNormalText),
      'teks di kartu pink': (pastel.onPink, pastel.pink, minimumNormalText),
      'teks di kartu merah pastel':
          (pastel.onSoftDanger, pastel.softDanger, minimumNormalText),
      'teks di kartu netral': (pastel.onNeutral, pastel.neutral, minimumNormalText),
      'teks di gradasi awal (besar)': (pastel.onHero, pastel.heroFrom, minimumLargeText),
      'teks di gradasi akhir (besar)': (pastel.onHero, pastel.heroTo, minimumLargeText),
      'status hijau di kartu': (status.success, pastel.mint, minimumNormalText),
      'status kuning di kartu': (status.warning, pastel.mango, minimumNormalText),
      'status merah di kartu': (status.danger, pastel.softDanger, minimumNormalText),
    };

    pairs.forEach((name, pair) {
      test(name, () {
        final ratio = contrastRatio(pair.$1, pair.$2);
        expect(
          ratio,
          greaterThanOrEqualTo(pair.$3),
          reason: '$name hanya $ratio, minimal ${pair.$3}',
        );
      });
    });
  });
}
