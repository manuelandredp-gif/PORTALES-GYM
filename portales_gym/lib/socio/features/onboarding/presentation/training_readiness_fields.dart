import 'package:flutter/material.dart';

import '../../../../core/models/onboarding_draft.dart';
import 'onboarding_choices.dart';

class TrainingReadinessFields extends StatelessWidget {
  const TrainingReadinessFields({
    super.key,
    required this.draft,
    required this.onChange,
  });
  final OnboardingDraft draft;
  final void Function(String, Object?) onChange;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text('Tu experiencia', style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: 12),
      Choices(
        field: 'level',
        values: const {
          'principiante': 'Principiante',
          'intermedio': 'Intermedio',
          'avanzado': 'Avanzado',
        },
        draft: draft,
        onChange: onChange,
      ),
      const SizedBox(height: 24),
      Text(
        '¿Cómo estás entrenando ahora?',
        style: Theme.of(context).textTheme.titleMedium,
      ),
      const SizedBox(height: 8),
      const Text(
        'Tu experiencia pasada y tu estado actual pueden ser distintos. Si no lo indicas, la propuesta empezará de forma conservadora.',
      ),
      const SizedBox(height: 12),
      Choices(
        field: 'training_status',
        values: OnboardingDraft.trainingStatuses,
        draft: draft,
        onChange: onChange,
      ),
      const SizedBox(height: 24),
      Text(
        'Tiempo disponible por sesión',
        style: Theme.of(context).textTheme.titleMedium,
      ),
      const SizedBox(height: 12),
      Choices(
        field: 'session_minutes',
        values: const {
          '30': '30 minutos',
          '45': '45 minutos',
          '60': '60 minutos',
          '75': '75 minutos',
        },
        draft: draft,
        onChange: onChange,
      ),
    ],
  );
}
