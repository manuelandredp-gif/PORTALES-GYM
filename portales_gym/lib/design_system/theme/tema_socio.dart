import 'package:flutter/material.dart';

import '../tokens/colores.dart';
import '../tokens/espaciado.dart';
import '../tokens/radios.dart';
import '../tokens/tipografia.dart';

/// Tema oscuro de la app del socio, con los colores y medidas del MVP.
abstract final class TemaSocio {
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

      appBarTheme: AppBarTheme(
        backgroundColor: AppColores.fondo,
        foregroundColor: AppColores.texto,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: textos.titleLarge,
      ),

      // Botón principal: amarillo con texto oscuro (.btn.primary del MVP).
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColores.acento,
          foregroundColor: AppColores.tinta,
          disabledBackgroundColor: AppColores.superficie3,
          disabledForegroundColor: AppColores.textoApagado,
          minimumSize: const Size.fromHeight(52),
          shape: const RoundedRectangleBorder(borderRadius: AppRadios.bordeMedio),
          textStyle: textos.labelLarge,
        ),
      ),

      // Botón secundario: oscuro con borde (.btn del MVP).
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColores.texto,
          backgroundColor: AppColores.superficie2,
          minimumSize: const Size.fromHeight(52),
          side: const BorderSide(color: AppColores.borde),
          shape: const RoundedRectangleBorder(borderRadius: AppRadios.bordeMedio),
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
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppEspaciado.ml,
          vertical: AppEspaciado.ml,
        ),
        // textoTenue: 4.8:1 sobre superficie2 (textoApagado solo daba 3.6:1, bajo el mínimo AA).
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

      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppColores.fondoProfundo,
        indicatorColor: AppColores.acentoTinte12,
        labelTextStyle: WidgetStatePropertyAll(textos.labelSmall),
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
