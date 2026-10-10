import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'colores.dart';

/// Tipografías del MVP:
/// - Títulos y números grandes: Big Shoulders (en el MVP, "Big Shoulders Display").
/// - Texto y botones: Inter.
///
/// Los tamaños siguen los más usados en la maqueta (11–15 px en texto).
abstract final class AppTipografia {
  /// `true`: descarga las fuentes de Google Fonts (desarrollo).
  /// Las pruebas lo ponen en `false` porque no tienen internet.
  /// Pendiente S9: incluir las fuentes en assets/fonts para que funcionen sin conexión.
  static bool descargarFuentes = true;

  static TextStyle _titulo(double tamano, FontWeight peso) {
    final estilo = TextStyle(
      fontSize: tamano,
      fontWeight: peso,
      color: AppColores.texto,
      height: 1.05,
    );
    return descargarFuentes
        ? GoogleFonts.bigShoulders(textStyle: estilo)
        : estilo.copyWith(fontFamily: 'Big Shoulders');
  }

  static TextStyle _texto(double tamano, FontWeight peso, {Color color = AppColores.texto}) {
    final estilo = TextStyle(fontSize: tamano, fontWeight: peso, color: color, height: 1.4);
    return descargarFuentes ? GoogleFonts.inter(textStyle: estilo) : estilo.copyWith(fontFamily: 'Inter');
  }

  static TextTheme get textTheme => TextTheme(
        displayLarge: _titulo(40, FontWeight.w900), // cifras grandes (kcal, peso)
        displayMedium: _titulo(32, FontWeight.w800),
        headlineMedium: _titulo(26, FontWeight.w800), // títulos de pantalla
        titleLarge: _titulo(20, FontWeight.w700), // títulos de tarjeta
        titleMedium: _texto(16, FontWeight.w600),
        bodyLarge: _texto(15, FontWeight.w400),
        bodyMedium: _texto(14, FontWeight.w400),
        bodySmall: _texto(12.5, FontWeight.w400, color: AppColores.textoTenue),
        labelLarge: _texto(15, FontWeight.w700), // botones
        labelMedium: _texto(13, FontWeight.w600),
        labelSmall: _texto(11, FontWeight.w600, color: AppColores.textoTenue),
      );
}
