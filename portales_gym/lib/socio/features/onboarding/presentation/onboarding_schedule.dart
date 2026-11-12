import 'package:flutter/material.dart';

import '../../../../core/models/onboarding_draft.dart';
import '../../../../core/domain/services/nutrition_calculator.dart';

class TrainingScheduleFields extends StatelessWidget {
  const TrainingScheduleFields({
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
      if (draft.number('days_per_week') == null)
        TrainingFrequencyCards(draft: draft, onChange: onChange)
      else
        ExpansionTile(
          key: ValueKey('frequency:${draft.text('days_per_week')}'),
          leading: const Icon(Icons.calendar_month_outlined),
          title: Text('${draft.text('days_per_week')} días por semana'),
          subtitle: const Text('Cambiar frecuencia'),
          children: [TrainingFrequencyCards(draft: draft, onChange: onChange)],
        ),
      const SizedBox(height: 24),
      Text(
        'Tu semana, a tu ritmo',
        style: Theme.of(context).textTheme.titleLarge,
      ),
      const Text('Marca los días y el horario aproximado de cada sesión.'),
      const SizedBox(height: 12),
      for (final day in OnboardingDraft.weekdays.entries)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(day.value),
                  value: draft.trainingSchedule.containsKey(day.key),
                  onChanged: (selected) {
                    final next = {...draft.trainingSchedule};
                    if (selected == true) {
                      next[day.key] = '';
                    } else {
                      next.remove(day.key);
                    }
                    onChange('training_schedule', next);
                  },
                ),
                if (draft.trainingSchedule.containsKey(day.key))
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final slot in const {
                        'manana': 'Mañana',
                        'tarde': 'Tarde',
                        'noche': 'Noche',
                      }.entries)
                        ChoiceChip(
                          label: Text(slot.value),
                          selected: draft.trainingSchedule[day.key] == slot.key,
                          onSelected: (_) => onChange('training_schedule', {
                            ...draft.trainingSchedule,
                            day.key: slot.key,
                          }),
                        ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      if (draft.number('days_per_week') != null && draft.scheduleError != null)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Text(
            draft.scheduleError!,
            semanticsLabel: draft.scheduleError,
          ),
        ),
      const SizedBox(height: 24),
      Text(
        'Actividad de todo tu día',
        style: Theme.of(context).textTheme.titleLarge,
      ),
      const Text(
        'Considera trabajo, desplazamientos, caminatas y entrenamiento. Ir más días al gimnasio no determina por sí solo este nivel.',
      ),
      for (var i = 0; i < NutritionCalculator.activityFactors.length; i++)
        Card(
          child: ListTile(
            leading: Icon(
              draft.number('activity_factor') ==
                          NutritionCalculator.activityFactors[i] &&
                      draft.answers['activity_manual'] == true
                  ? Icons.check_circle
                  : Icons.radio_button_unchecked,
            ),
            title: Text(NutritionCalculator.activityLabels[i]),
            subtitle: Text(NutritionCalculator.activityDescriptions[i]),
            selected:
                draft.number('activity_factor') ==
                    NutritionCalculator.activityFactors[i] &&
                draft.answers['activity_manual'] == true,
            onTap: () => onChange(
              'activity_factor',
              NutritionCalculator.activityFactors[i],
            ),
          ),
        ),
      if (draft.activityError != null) Text(draft.activityError!),
      const SizedBox(height: 16),
      CaloriePreview(draft: draft),
    ],
  );
}

class CaloriePreview extends StatelessWidget {
  const CaloriePreview({super.key, required this.draft});
  final OnboardingDraft draft;
  @override
  Widget build(BuildContext context) {
    final estimate = draft.estimate;
    if (estimate == null) {
      return const Text(
        'Completa tus medidas y objetivo para ver tu estimación. Si tu caso requiere revisión profesional, no asignaremos una meta automática.',
      );
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('TU ENERGÍA DIARIA · ESTIMACIÓN'),
            Text(
              '${estimate.kcal.round()} kcal',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            Text(
              'Proteína ${estimate.protein.round()} g · Carbohidratos ${estimate.carbs.round()} g · Grasas ${estimate.fat.round()} g',
            ),
            const SizedBox(height: 8),
            Text(
              'TMB ${estimate.bmr.round()} kcal · Gasto ${estimate.expenditure.round()} kcal',
            ),
            if (estimate.floorApplied)
              const Text(
                'Se aplicó el límite de la app: 1500 kcal para mujeres / 1800 para hombres. No es un mínimo médico universal. Revisa la estimación con tu nutricionista.',
              ),
            if (draft.text('goal') == 'grasa' &&
                estimate.kcal >= estimate.expenditure)
              const Text(
                'Esta estimación no deja un déficit respecto a tu gasto calculado. No permite anticipar pérdida de grasa; solicita revisión profesional.',
              ),
            const SizedBox(height: 8),
            const Text(
              'La fórmula orienta el punto de partida. Ajusta con un profesional según tu evolución; no predice una pérdida de peso exacta.',
            ),
          ],
        ),
      ),
    );
  }
}

class TrainingFrequencyCards extends StatelessWidget {
  const TrainingFrequencyCards({
    super.key,
    required this.draft,
    required this.onChange,
  });
  final OnboardingDraft draft;
  final void Function(String, Object?) onChange;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final columns = MediaQuery.textScalerOf(context).scale(16) > 24 ? 2 : 3;
      final width = (constraints.maxWidth - 12 * (columns - 1)) / columns;
      return Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          for (var i = 1; i <= 7; i++)
            SizedBox(
              width: width,
              child: Semantics(
                selected: draft.number('days_per_week') == i,
                child: Card(
                  margin: EdgeInsets.zero,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                    side: BorderSide(
                      color: draft.number('days_per_week') == i
                          ? Theme.of(context).colorScheme.primary
                          : Theme.of(context).colorScheme.outlineVariant,
                    ),
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: () => onChange('days_per_week', '$i'),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        children: [
                          if (draft.number('days_per_week') == i)
                            Icon(
                              Icons.check_circle,
                              size: 18,
                              color: Theme.of(context).colorScheme.primary,
                            )
                          else
                            const SizedBox(height: 18),
                          Text(
                            '$i',
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                          Text(
                            i == 1 ? 'día' : 'días',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      );
    },
  );
}
