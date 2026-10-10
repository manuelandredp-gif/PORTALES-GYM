import 'package:flutter/animation.dart';

/// Animaciones del MVP (`src/design/animations.css`).
abstract final class AppAnimaciones {
  static const rapida = Duration(milliseconds: 180); // transiciones de botones
  static const normal = Duration(milliseconds: 400); // riseIn, stepIn
  static const lenta = Duration(milliseconds: 650);

  static const curva = Curves.easeOutCubic;

  /// `riseIn`: el elemento aparece subiendo 18 px.
  static const double desplazamientoRiseIn = 18;

  /// `stepIn`: cada paso del cuestionario entra desde la derecha 30 px.
  static const double desplazamientoStepIn = 30;
}
