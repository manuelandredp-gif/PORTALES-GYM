import 'package:flutter/material.dart';

/// Botón secundario (oscuro con borde) de ancho completo. El estilo lo da el tema.
class BotonSecundario extends StatelessWidget {
  const BotonSecundario({
    super.key,
    required this.texto,
    required this.onPressed,
    this.icono,
  });

  final String texto;
  final VoidCallback? onPressed;
  final IconData? icono;

  @override
  Widget build(BuildContext context) {
    if (icono == null) {
      return OutlinedButton(onPressed: onPressed, child: Text(texto));
    }
    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: Icon(icono),
      label: Text(texto),
    );
  }
}
