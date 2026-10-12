import 'package:flutter/material.dart';

import '../../design_system/design_system.dart';

/// Marcador para las secciones del panel que se construyen en fases siguientes.
/// Evita menús muertos: el staff ve la sección y en qué fase llega.
class Proximamente extends StatelessWidget {
  const Proximamente({super.key, required this.titulo, required this.fase});

  final String titulo;

  /// Texto como "Fase VI" o "Fase VII".
  final String fase;

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.construction_outlined,
            size: 48,
            color: AppColores.textoTenue,
          ),
          const SizedBox(height: AppEspaciado.m),
          Text(titulo, style: textos.headlineSmall),
          const SizedBox(height: AppEspaciado.xs),
          Text('Disponible en la $fase.', style: textos.bodyMedium),
        ],
      ),
    );
  }
}
