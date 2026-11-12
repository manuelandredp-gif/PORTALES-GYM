import 'package:flutter/material.dart';

import '../../../core/models/onboarding_draft.dart';
import '../../../core/models/training.dart';
import '../../../core/models/training_plan_review.dart';

class TrainingPlanReviewPanel extends StatelessWidget {
  const TrainingPlanReviewPanel({
    super.key,
    required this.routine,
    this.preferences,
  });
  final TrainingRoutine routine;
  final OnboardingDraft? preferences;
  @override
  Widget build(BuildContext context) {
    final review = TrainingPlanReview(routine, preferences);
    return Card(
      child: ExpansionTile(
        leading: const Icon(Icons.fact_check_outlined),
        title: const Text('Cómo está distribuido tu entrenamiento'),
        subtitle: Text(
          routine.source == 'plantilla'
              ? 'Base introductoria · revisión con tu entrenador'
              : 'Frecuencia, series y recuperación',
        ),
        expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
        childrenPadding: const EdgeInsets.all(16),
        children: [
          if (routine.source == 'plantilla')
            const Text(
              'El respaldo usa ejercicios básicos de peso corporal. No equivale a una rutina completa con las máquinas del gimnasio.',
            ),
          const Text(
            'Sesiones y series previstas por zona; no son entrenamientos completados ni series efectivas de cada músculo.',
          ),
          const SizedBox(height: 12),
          for (final zone in TrainingPlanReview.zoneLabels.entries)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text(
                '${zone.value}: ${review.sessionsByZone[zone.key] ?? 0} ${(review.sessionsByZone[zone.key] ?? 0) == 1 ? 'sesión' : 'sesiones'} · ${review.setsByZone[zone.key] ?? 0} series/semana',
              ),
            ),
          if (review.unclassifiedItems > 0)
            const Text(
              'Faltan zonas en el catálogo de algunos ejercicios. El recuento está incompleto.',
            ),
          if (review.lowFrequencyRegions.isNotEmpty)
            Text(
              'Menos de dos sesiones declaradas: ${review.lowFrequencyRegions.join(', ')}. Revisa el reparto con tu entrenador; una sesión también aporta beneficios.',
            ),
          if (review.consecutiveZones.isNotEmpty)
            Text(
              'Zonas repetidas en días consecutivos: ${review.consecutiveZones.map((z) => TrainingPlanReview.zoneLabels[z]).join(', ')}. Valora volumen, intensidad y recuperación con tu entrenador.',
            ),
          if (review.scheduleSuggested)
            const Text(
              'La revisión usa un horario sugerido. Confirma tus días en Editar plan.',
            ),
          const SizedBox(height: 12),
          const Text(
            'Progresa cuando completes las series con control y una carga que puedas manejar. No es necesario llegar al fallo en cada serie. La app no aumenta automáticamente tus pesos.',
          ),
          const SizedBox(height: 8),
          const Text(
            'Base: guía ACSM 2026 para adultos sanos. La clasificación por zonas no certifica un programa individual completo.',
          ),
        ],
      ),
    );
  }
}
