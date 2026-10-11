import 'package:flutter/material.dart';

import '../tokens/colores.dart';

/// Botón principal (amarillo) de ancho completo. El estilo lo da el tema;
/// este widget agrega el estado de carga con un indicador.
///
/// Mientras [cargando] es `true` el botón se deshabilita y muestra un spinner,
/// para evitar envíos dobles.
class BotonPrimario extends StatelessWidget {
  const BotonPrimario({
    super.key,
    required this.texto,
    required this.onPressed,
    this.cargando = false,
  });

  final String texto;
  final VoidCallback? onPressed;
  final bool cargando;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: cargando ? null : onPressed,
      child: cargando
          ? const SizedBox(
              height: 22,
              width: 22,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                color: AppColores.tinta,
              ),
            )
          : Text(texto),
    );
  }
}
