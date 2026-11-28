import 'package:flutter/painting.dart';

/// Radios de borde del MVP (los más usados: 18, 20, 22, 14 px).
abstract final class AppRadios {
  static const double chico = 4; // insignias pequeñas
  static const double medio = 14; // botones y campos
  static const double tarjeta = 18; // tarjetas (el más usado)
  static const double grande = 22; // banners y hojas inferiores
  static const double pildora = 999; // chips

  static const BorderRadius bordeMedio = BorderRadius.all(
    Radius.circular(medio),
  );
  static const BorderRadius bordeTarjeta = BorderRadius.all(
    Radius.circular(tarjeta),
  );
  static const BorderRadius bordeGrande = BorderRadius.all(
    Radius.circular(grande),
  );
}
