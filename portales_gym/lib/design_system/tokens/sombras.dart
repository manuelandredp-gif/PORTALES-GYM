import 'package:flutter/painting.dart';

/// Sombras del MVP (`--shadow-*` en tokens.css).
abstract final class AppSombras {
  static const chica = [
    BoxShadow(color: Color(0x80000000), offset: Offset(0, 4), blurRadius: 14),
  ]; // --shadow-sm

  static const tarjeta = [
    BoxShadow(color: Color(0xA6000000), offset: Offset(0, 10), blurRadius: 34),
  ]; // --shadow-card

  static const hoja = [
    BoxShadow(color: Color(0xBF000000), offset: Offset(0, 18), blurRadius: 50),
  ]; // --shadow-sheet

  static const modal = [
    BoxShadow(color: Color(0xBF000000), offset: Offset(0, 20), blurRadius: 50),
  ]; // --shadow-modal
}
