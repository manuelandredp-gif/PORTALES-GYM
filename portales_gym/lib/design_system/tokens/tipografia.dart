import 'package:flutter/material.dart';

import 'colores.dart';

/// Tipografías del MVP, incluidas en la app (`assets/fonts/`, licencia SIL OFL):
/// - Títulos y números grandes: Big Shoulders (700, 800, 900).
/// - Texto y botones: Inter (400, 600, 700).
///
/// Los tamaños siguen los más usados en la maqueta (11–15 px en texto).
abstract final class AppTipografia {
  static const familiaTitulos = 'Big Shoulders';
  static const familiaTexto = 'Inter';

  static TextStyle _titulo(double tamano, FontWeight peso) => TextStyle(
        fontFamily: familiaTitulos,
        fontSize: tamano,
        fontWeight: peso,
        color: AppColores.texto,
        height: 1.05,
      );

  static TextStyle _texto(double tamano, FontWeight peso, {Color color = AppColores.texto}) =>
      TextStyle(
        fontFamily: familiaTexto,
        fontSize: tamano,
        fontWeight: peso,
        color: color,
        height: 1.4,
      );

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
