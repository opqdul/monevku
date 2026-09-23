import 'package:flutter/material.dart';

import 'app_colors.dart';

class AppTheme {
  const AppTheme._();

  static const _fontFamily = 'PlusJakartaSans';

  static const radiusCard = 24.0;
  static const radiusControl = 16.0;
  static const radiusSheet = 28.0;

  static ThemeData get light {
    final scheme = ColorScheme(
      brightness: Brightness.light,
      primary: AppColors.actionLight,
      onPrimary: Colors.white,
      primaryContainer: const Color(0xFFE7E4FF),
      onPrimaryContainer: const Color(0xFF2A2378),
      secondary: const Color(0xFF7C6F7A),
      onSecondary: Colors.white,
      secondaryContainer: AppColors.surfaceMutedLight,
      onSecondaryContainer: AppColors.textPrimaryLight,
      error: const Color(0xFF8C2F2F),
      onError: Colors.white,
      surface: AppColors.surfaceLight,
      onSurface: AppColors.textPrimaryLight,
      surfaceContainerLowest: Colors.white,
      surfaceContainerLow: const Color(0xFFFFFCFA),
      surfaceContainer: AppColors.surfaceMutedLight,
      surfaceContainerHigh: const Color(0xFFEAE2DE),
      onSurfaceVariant: AppColors.textSecondaryLight,
      outline: AppColors.outlineLight,
      outlineVariant: const Color(0xFFF5EEEB),
      shadow: const Color(0x14000000),
      scrim: const Color(0x80000000),
      inverseSurface: const Color(0xFF2F2A27),
      onInverseSurface: Colors.white,
      inversePrimary: AppColors.actionDark,
    );
    return _base(scheme, PastelPalette.light, StatusPalette.light, AppColors.bgLight);
  }

  static ThemeData get dark {
    final scheme = ColorScheme(
      brightness: Brightness.dark,
      primary: AppColors.actionDark,
      onPrimary: const Color(0xFF231C6B),
      primaryContainer: const Color(0xFF322A73),
      onPrimaryContainer: const Color(0xFFDCD8FF),
      secondary: const Color(0xFFB9B0B8),
      onSecondary: const Color(0xFF2B2529),
      secondaryContainer: AppColors.surfaceMutedDark,
      onSecondaryContainer: AppColors.textPrimaryDark,
      error: const Color(0xFFF5B5B5),
      onError: const Color(0xFF3A1A1A),
      surface: AppColors.surfaceDark,
      onSurface: AppColors.textPrimaryDark,
      surfaceContainerLowest: const Color(0xFF161311),
      surfaceContainerLow: const Color(0xFF191614),
      surfaceContainer: AppColors.surfaceMutedDark,
      surfaceContainerHigh: const Color(0xFF322C28),
      onSurfaceVariant: AppColors.textSecondaryDark,
      outline: AppColors.outlineDark,
      outlineVariant: const Color(0xFF2A2623),
      shadow: const Color(0x66000000),
      scrim: const Color(0x99000000),
      inverseSurface: const Color(0xFFF3EFEC),
      onInverseSurface: const Color(0xFF1C1917),
      inversePrimary: AppColors.actionLight,
    );
    return _base(scheme, PastelPalette.dark, StatusPalette.dark, AppColors.bgDark);
  }

  static ThemeData _base(
    ColorScheme scheme,
    PastelPalette pastel,
    StatusPalette status,
    Color background,
  ) {
    final textTheme = _textTheme(scheme);
    final isDark = scheme.brightness == Brightness.dark;
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: background,
      fontFamily: _fontFamily,
      textTheme: textTheme,
      extensions: [pastel, status],
      splashFactory: InkSparkle.splashFactory,
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.titleLarge,
        iconTheme: IconThemeData(color: scheme.onSurface),
      ),
      cardTheme: CardThemeData(
        color: scheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusCard),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 52),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusControl),
          ),
          textStyle: textTheme.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 52),
          side: BorderSide(color: scheme.primary.withValues(alpha: 0.35)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusControl),
          ),
          textStyle: textTheme.labelLarge,
          foregroundColor: scheme.primary,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          textStyle: textTheme.labelLarge,
          foregroundColor: scheme.primary,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainer,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusControl),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusControl),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusControl),
          borderSide: BorderSide(color: scheme.primary, width: 1.5),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: scheme.primaryContainer,
        height: 68,
        elevation: 0,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return textTheme.labelMedium?.copyWith(
            color: selected ? scheme.onSurface : scheme.onSurfaceVariant,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 22,
            color: selected ? scheme.onPrimaryContainer : scheme.onSurfaceVariant,
          );
        }),
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant,
        thickness: 1,
        space: 1,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(radiusSheet)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: scheme.inverseSurface,
        contentTextStyle:
            textTheme.bodyMedium?.copyWith(color: scheme.onInverseSurface),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusControl),
        ),
      ),
      timePickerTheme: TimePickerThemeData(
        backgroundColor: scheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusCard),
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: scheme.primary,
        linearTrackColor:
            isDark ? scheme.surfaceContainerHigh : const Color(0xFFF1E9E5),
        linearMinHeight: 8,
      ),
    );
  }

  static TextTheme _textTheme(ColorScheme scheme) {
    return const TextTheme(
      displaySmall: TextStyle(
        fontSize: 40,
        fontWeight: FontWeight.w700,
        height: 44 / 40,
        letterSpacing: -1.2,
      ),
      headlineMedium: TextStyle(
        fontSize: 28,
        fontWeight: FontWeight.w700,
        height: 34 / 28,
        letterSpacing: -0.6,
      ),
      headlineSmall: TextStyle(
        fontSize: 24,
        fontWeight: FontWeight.w700,
        height: 30 / 24,
        letterSpacing: -0.4,
      ),
      titleLarge: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w600,
        height: 26 / 20,
        letterSpacing: -0.2,
      ),
      titleMedium: TextStyle(
        fontSize: 17,
        fontWeight: FontWeight.w600,
        height: 24 / 17,
        letterSpacing: -0.1,
      ),
      bodyLarge: TextStyle(fontSize: 16, fontWeight: FontWeight.w400, height: 24 / 16),
      bodyMedium: TextStyle(fontSize: 15, fontWeight: FontWeight.w400, height: 22 / 15),
      bodySmall: TextStyle(fontSize: 12, fontWeight: FontWeight.w400, height: 16 / 12),
      labelLarge: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, letterSpacing: 0.1),
      labelMedium: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, letterSpacing: 0.2),
      labelSmall: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, letterSpacing: 0.8),
    ).apply(
      bodyColor: scheme.onSurface,
      displayColor: scheme.onSurface,
    );
  }
}

/// Bayangan kartu. Di mode gelap diganti garis tepi tipis.
List<BoxShadow> softShadow(BuildContext context) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  if (isDark) return const [];
  return const [
    BoxShadow(color: Color(0x0D1F1B18), blurRadius: 20, offset: Offset(0, 6)),
    BoxShadow(color: Color(0x081F1B18), blurRadius: 4, offset: Offset(0, 1)),
  ];
}
