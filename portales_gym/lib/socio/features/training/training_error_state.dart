import 'package:flutter/material.dart';

import '../../../core/errors/failure.dart';
import '../../../design_system/design_system.dart';

class TrainingErrorState extends StatelessWidget {
  const TrainingErrorState({
    super.key,
    required this.error,
    required this.onRetry,
  });
  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.all(20),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        MobileEmptyState(
          icon: error is SinConexion
              ? Icons.cloud_off_outlined
              : Icons.error_outline,
          title: error is SinConexion
              ? 'Sin conexión'
              : 'Entrenamiento no disponible',
          detail: error is Failure
              ? (error as Failure).mensaje
              : 'No se pudo cargar tu entrenamiento. Inténtalo de nuevo.',
        ),
        FilledButton.icon(
          onPressed: onRetry,
          icon: const Icon(Icons.refresh),
          label: const Text('Reintentar'),
        ),
      ],
    ),
  );
}
