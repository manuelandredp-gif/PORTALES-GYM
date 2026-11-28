import 'package:flutter/painting.dart';

/// Paleta de Portales Gym, tomada de `Maqueta MVP del applicativo/src/design/tokens.css`.
///
/// Los derivados `color-mix(...)` del CSS se calcularon una sola vez y se
/// escriben aquí como valores fijos.
abstract final class AppColores {
  // Marca
  static const acento = Color(0xFFF2D307); // --acc
  static const acentoBrillante = Color(0xFFFFD600); // --acc-bright
  static const tinta = Color(0xFF0B0D09); // --ink (texto sobre el acento)

  // Fondos y superficies (modo oscuro)
  static const fondo = Color(0xFF080809); // --bg
  static const fondoProfundo = Color(0xFF050506); // --bg-deep
  static const fondoTarjeta = Color(0xFF0D0E12); // --bg-card
  static const superficie1 = Color(0xFF121214); // --s1
  static const superficie2 = Color(0xFF1A1A1D); // --s2
  static const superficie3 = Color(0xFF222329); // --s3
  static const borde = Color(0x14FFFFFF); // --border (blanco 8 %)
  static const bordeFoco = Color(0x59F2D307); // --border-focus (acento 35 %)

  // Texto
  static const texto = Color(0xFFF4F4F5); // --tx
  static const textoTenue = Color(0xFF86868C); // --tx-muted
  /// --tx-dim. Contraste 3.6–4.1:1: solo para elementos desactivados o texto grande
  /// (≥ 18 px). Para texto normal usar [textoTenue] (≥ 4.8:1).
  static const textoApagado = Color(0xFF71717A);
  static const textoClaro = Color(0xFFD1D1D6); // --tx-light

  // Acentos funcionales
  static const secundario = Color(0xFF38E1FF); // --c2 (cian)
  static const alerta = Color(0xFFFF5A47); // --warn
  static const exito = Color(0xFF22C55E); // --success

  // Derivados del acento
  static const acentoTexto = Color(0xFFF7E56F); // --acc-text
  static const acentoTextoTenue = Color(0xFFB9AC59); // --acc-text-dim
  static const acentoMedio = Color(0xFF918011); // --acc-mid
  static const acentoBrillo = Color(0x29F2D307); // --acc-glow (16 %)
  static const acentoBrilloFuerte = Color(
    0x73F2D307,
  ); // --acc-glow-strong (45 %)
  static const acentoTinte8 = Color(0x14F2D307); // --acc-a8
  static const acentoTinte12 = Color(0x1FF2D307); // --acc-a12
  static const acentoTinte22 = Color(0x38F2D307); // --acc-a22

  // Derivados de cian y alerta
  static const secundarioTexto = Color(0xFF92EFFF); // --c2-text
  static const secundarioTinte = Color(0x2638E1FF); // --c2-a14 (15 %)
  static const alertaFondo = Color(0xFF2C1411); // --warn-bg
  static const alertaTexto = Color(0xFFFFB3AA); // --warn-text
}
