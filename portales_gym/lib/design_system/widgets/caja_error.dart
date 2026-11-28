import 'package:flutter/material.dart';

import '../tokens/colores.dart';
import '../tokens/espaciado.dart';
import '../tokens/radios.dart';

/// Recuadro rojo para mostrar un error encima de un formulario.
/// Si [mensaje] es `null` no ocupa espacio. Lo usan el login del socio y el del panel.
class CajaError extends StatelessWidget {
  const CajaError({super.key, required this.mensaje});

  final String? mensaje;

  @override
  Widget build(BuildContext context) {
    if (mensaje == null) return const SizedBox.shrink();
    final textos = Theme.of(context).textTheme;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: AppEspaciado.l),
      padding: const EdgeInsets.all(AppEspaciado.ml),
      decoration: BoxDecoration(
        color: AppColores.alertaFondo,
        borderRadius: AppRadios.bordeMedio,
        border: Border.all(color: AppColores.alerta),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.error_outline,
            color: AppColores.alertaTexto,
            size: 20,
          ),
          const SizedBox(width: AppEspaciado.s),
          Expanded(
            child: Text(
              mensaje!,
              style: textos.bodyMedium?.copyWith(color: AppColores.alertaTexto),
            ),
          ),
        ],
      ),
    );
  }
}
