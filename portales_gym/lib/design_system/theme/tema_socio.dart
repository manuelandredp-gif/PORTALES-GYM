import 'package:flutter/material.dart';

import 'mobile_style.dart';

abstract final class TemaSocio {
  // Paleta del rediseño (fondo, tarjeta, tarjeta alternativa, borde, amarillo, textos).
  static const _carbon = Color(0xFF080D10);
  static const _carbonAlt = Color(0xFF0D151A);
  static const _steel = Color(0xFF111F26);
  static const _steelAlt = Color(0xFF15232A);
  static const _mist = Color(0xFFAEBBC2);
  static const _chalk = Color(0xFFF5F3EB);
  static const _gold = Color(0xFFFFD21A);
  static const _goldDeep = Color(0xFFEAB900);
  static const _error = Color(0xFFF06B62);
  static const _line = Color(0xFF344750);
  static final _dark = _build(false);
  static final _light = _build(true);
  static ThemeData get oscuro => _dark;
  static ThemeData get claro => _light;

  static ThemeData _build(bool light) {
    final ink = light ? _carbon : _chalk;
    final background = light ? _chalk : _carbon;
    final surface = light ? const Color(0xFFEAE5D8) : _steel;
    final colors = ColorScheme(
      brightness: light ? Brightness.light : Brightness.dark,
      primary: light ? _carbon : _gold,
      onPrimary: light ? _chalk : _carbon,
      secondary: light ? _steel : _goldDeep,
      onSecondary: light ? _chalk : _carbon,
      error: light ? const Color(0xFF9D241F) : _error,
      onError: light ? _chalk : _carbon,
      surface: surface,
      onSurface: ink,
      onSurfaceVariant: light ? const Color(0xFF47535A) : _mist,
      outline: light ? const Color(0xFF68747A) : _line,
      outlineVariant: light ? const Color(0xFFD3CEC2) : _line,
      surfaceContainerLowest: background,
      surfaceContainerLow: light ? surface : _carbonAlt,
      surfaceContainer: surface,
      surfaceContainerHigh: light ? surface : _steelAlt,
      surfaceContainerHighest: light ? surface : _steelAlt,
      surfaceTint: Colors.transparent,
      errorContainer: light ? const Color(0xFFFFDAD5) : const Color(0xFF4D2527),
      // Sobre el fondo de error, el rojo de la paleta queda bajo 4.5:1; este rosa sí cumple.
      onErrorContainer: light
          ? const Color(0xFF61110D)
          : const Color(0xFFFFB5AB),
    );
    TextStyle display(double size) => TextStyle(
      fontFamily: 'Inter',
      fontSize: size,
      fontWeight: FontWeight.w700,
      height: 1.05,
      color: ink,
    );
    TextStyle text(double size, FontWeight weight) => TextStyle(
      fontFamily: 'Inter',
      fontSize: size,
      fontWeight: weight,
      height: 1.45,
      color: ink,
    );
    final texts = TextTheme(
      displayLarge: display(44),
      displayMedium: display(34),
      displaySmall: display(34),
      headlineLarge: display(36),
      headlineMedium: display(30),
      headlineSmall: display(26),
      titleLarge: text(21, FontWeight.w700),
      titleMedium: text(17, FontWeight.w700),
      titleSmall: text(15, FontWeight.w600),
      bodyLarge: text(16, FontWeight.w400),
      bodyMedium: text(15, FontWeight.w400),
      bodySmall: text(
        13,
        light ? FontWeight.w600 : FontWeight.w400,
      ).copyWith(color: light ? ink : colors.onSurfaceVariant),
      labelLarge: text(16, FontWeight.w700),
      labelMedium: text(14, FontWeight.w600),
      labelSmall: text(12, FontWeight.w600),
    );
    const style = MobileStyle(featureSurface: _gold, featureInk: _carbon);
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(style.cardRadius),
      side: BorderSide(color: colors.outlineVariant),
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: colors,
      scaffoldBackgroundColor: background,
      textTheme: texts,
      extensions: const [style],
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        foregroundColor: ink,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleTextStyle: texts.titleMedium,
        centerTitle: false,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: colors.primary,
          foregroundColor: colors.onPrimary,
          disabledBackgroundColor: surface,
          disabledForegroundColor: colors.onSurfaceVariant,
          minimumSize: const Size.fromHeight(56),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          textStyle: texts.labelLarge?.copyWith(color: colors.onPrimary),
          animationDuration: Duration.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(style.cardRadius),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: ink,
          backgroundColor: Colors.transparent,
          side: BorderSide(color: colors.outline),
          minimumSize: const Size.fromHeight(56),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          textStyle: texts.labelLarge?.copyWith(color: ink),
          animationDuration: Duration.zero,
          shape: shape,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: colors.primary,
          minimumSize: const Size(48, 48),
          textStyle: texts.labelMedium?.copyWith(color: colors.primary),
          animationDuration: Duration.zero,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        contentPadding: const EdgeInsets.all(18),
        labelStyle: texts.bodyMedium?.copyWith(color: colors.onSurfaceVariant),
        hintStyle: texts.bodyMedium?.copyWith(color: colors.onSurfaceVariant),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(style.cardRadius),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(style.cardRadius),
          borderSide: BorderSide(color: colors.outlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(style.cardRadius),
          borderSide: BorderSide(color: colors.primary, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(style.cardRadius),
          borderSide: BorderSide(color: colors.error),
        ),
      ),
      cardTheme: CardThemeData(
        color: surface.withValues(alpha: light ? 1 : .90),
        elevation: 0,
        margin: const EdgeInsets.only(bottom: 14),
        shape: shape,
      ),
      listTileTheme: ListTileThemeData(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 10,
        ),
        iconColor: colors.secondary,
        textColor: ink,
        titleTextStyle: texts.titleMedium,
        subtitleTextStyle: texts.bodySmall,
        minVerticalPadding: 12,
      ),
      dividerTheme: DividerThemeData(color: colors.outlineVariant, space: 24),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: colors.primary,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => texts.labelSmall?.copyWith(
            color: states.contains(WidgetState.selected)
                ? colors.primary
                : colors.onSurfaceVariant,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected)
                ? colors.onPrimary
                : colors.onSurfaceVariant,
          ),
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: colors.primary,
        linearMinHeight: 6,
        borderRadius: BorderRadius.circular(8),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: surface,
        selectedColor: colors.primary,
        labelStyle: texts.labelMedium,
        side: BorderSide(color: colors.outlineVariant),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        padding: const EdgeInsets.all(10),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: colors.primary,
        contentTextStyle: texts.bodyMedium?.copyWith(color: colors.onPrimary),
      ),
      checkboxTheme: CheckboxThemeData(
        checkColor: WidgetStatePropertyAll(colors.onPrimary),
      ),
    );
  }
}
