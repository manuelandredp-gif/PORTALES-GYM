import 'package:flutter/material.dart';

import '../tokens/colores.dart';
import '../tokens/espaciado.dart';
import '../tokens/radios.dart';
import '../tokens/tipografia.dart';

/// Tema del panel admin (Flutter Web). Comparte la paleta oscura de marca con la
/// app del socio ([TemaSocio]), pero ajustado a escritorio: botones compactos,
/// menú lateral y tablas de datos legibles con mucha información.
abstract final class TemaAdmin {
  static ThemeData get oscuro {
    final textos = AppTipografia.textTheme;

    const colores = ColorScheme.dark(
      primary: AppColores.acento,
      onPrimary: AppColores.tinta,
      secondary: AppColores.secundario,
      onSecondary: AppColores.tinta,
      error: AppColores.alerta,
      onError: AppColores.tinta,
      surface: AppColores.superficie1,
      onSurface: AppColores.texto,
      onSurfaceVariant: AppColores.textoTenue,
      surfaceContainerLowest: AppColores.fondoProfundo,
      surfaceContainerLow: AppColores.fondoTarjeta,
      surfaceContainer: AppColores.superficie1,
      surfaceContainerHigh: AppColores.superficie2,
      surfaceContainerHighest: AppColores.superficie3,
      outline: AppColores.borde,
      outlineVariant: AppColores.borde,
    );

    final bordeCampo = OutlineInputBorder(
      borderRadius: AppRadios.bordeMedio,
      borderSide: const BorderSide(color: AppColores.borde),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colores,
      scaffoldBackgroundColor: AppColores.fondo,
      textTheme: textos,
      dividerColor: AppColores.borde,
      dividerTheme: const DividerThemeData(color: AppColores.borde, space: 1),

      appBarTheme: AppBarTheme(
        backgroundColor: AppColores.fondoProfundo,
        foregroundColor: AppColores.texto,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: textos.titleLarge,
      ),

      // En escritorio los botones no ocupan todo el ancho: se dimensionan al texto.
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColores.acento,
          foregroundColor: AppColores.tinta,
          disabledBackgroundColor: AppColores.superficie3,
          disabledForegroundColor: AppColores.textoApagado,
          minimumSize: const Size(0, 44),
          padding: const EdgeInsets.symmetric(horizontal: AppEspaciado.l),
          shape: const RoundedRectangleBorder(
            borderRadius: AppRadios.bordeMedio,
          ),
          textStyle: textos.labelLarge,
        ),
      ),

      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColores.texto,
          backgroundColor: AppColores.superficie2,
          minimumSize: const Size(0, 44),
          padding: const EdgeInsets.symmetric(horizontal: AppEspaciado.l),
          side: const BorderSide(color: AppColores.borde),
          shape: const RoundedRectangleBorder(
            borderRadius: AppRadios.bordeMedio,
          ),
          textStyle: textos.labelLarge,
        ),
      ),

      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColores.acentoTexto,
          textStyle: textos.labelMedium,
        ),
      ),

      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColores.superficie2,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppEspaciado.ml,
          vertical: AppEspaciado.m,
        ),
        hintStyle: textos.bodyMedium?.copyWith(color: AppColores.textoTenue),
        labelStyle: textos.bodyMedium?.copyWith(color: AppColores.textoTenue),
        border: bordeCampo,
        enabledBorder: bordeCampo,
        focusedBorder: bordeCampo.copyWith(
          borderSide: const BorderSide(color: AppColores.acento, width: 1.5),
        ),
        errorBorder: bordeCampo.copyWith(
          borderSide: const BorderSide(color: AppColores.alerta),
        ),
        focusedErrorBorder: bordeCampo.copyWith(
          borderSide: const BorderSide(color: AppColores.alerta, width: 1.5),
        ),
      ),

      cardTheme: const CardThemeData(
        color: AppColores.fondoTarjeta,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadios.bordeTarjeta,
          side: BorderSide(color: AppColores.borde),
        ),
      ),

      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: AppColores.fondoProfundo,
        indicatorColor: AppColores.acentoTinte12,
        selectedIconTheme: const IconThemeData(color: AppColores.acento),
        unselectedIconTheme: const IconThemeData(color: AppColores.textoTenue),
        selectedLabelTextStyle: textos.labelMedium?.copyWith(
          color: AppColores.texto,
        ),
        unselectedLabelTextStyle: textos.labelMedium?.copyWith(
          color: AppColores.textoTenue,
        ),
      ),

      dataTableTheme: DataTableThemeData(
        headingTextStyle: textos.labelMedium?.copyWith(
          color: AppColores.textoTenue,
        ),
        dataTextStyle: textos.bodyMedium,
        dividerThickness: 1,
        headingRowColor: const WidgetStatePropertyAll(AppColores.fondoProfundo),
      ),

      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColores.superficie3,
        contentTextStyle: textos.bodyMedium,
        behavior: SnackBarBehavior.floating,
        shape: const RoundedRectangleBorder(borderRadius: AppRadios.bordeMedio),
      ),

      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColores.acento,
      ),
    );
  }
}
