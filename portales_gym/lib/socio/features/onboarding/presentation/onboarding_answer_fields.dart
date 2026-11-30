import 'package:flutter/material.dart';

import '../../../../core/models/onboarding_draft.dart';
import '../../../../core/domain/services/nutrition_calculator.dart';
import 'onboarding_schedule.dart';

const dietLabels = {
  'omnivora': 'Omnívora',
  'vegetariana': 'Vegetariana',
  'vegana': 'Vegana',
};
const avoidLabels = {'gluten': 'Sin gluten', 'leche': 'Sin lácteos'};
const allergenLabels = {
  'gluten': 'Gluten / trigo',
  'leche': 'Leche',
  'huevo': 'Huevo',
  'mani': 'Maní',
  'nueces': 'Frutos secos',
  'soya': 'Soya',
  'pescado': 'Pescado',
  'mariscos': 'Mariscos',
};

String _labels(Iterable<Object?> keys, Map<String, String> labels) =>
    keys.map((key) => labels[key] ?? '$key').join(', ');

String _allergies(OnboardingDraft draft) {
  final all = [
    if (draft.list('allergens').isNotEmpty)
      _labels(draft.list('allergens'), allergenLabels),
    if (draft.text('allergies').trim().isNotEmpty)
      draft.text('allergies').trim(),
  ].join(', ');
  return all.isEmpty ? 'Ninguna' : all;
}

class AnswerField extends StatelessWidget {
  const AnswerField({
    super.key,
    required this.field,
    required this.label,
    required this.draft,
    required this.onChange,
    this.numeric = false,
    this.lines = 1,
    this.helper,
  });
  final String field, label;
  final OnboardingDraft draft;
  final void Function(String, Object?) onChange;
  final bool numeric;
  final int lines;

  /// Texto bajo el campo; a diferencia de la etiqueta, se ajusta en varias líneas.
  final String? helper;
  bool get _imperial => draft.text('units') == 'imperial';
  String get _displayValue {
    final value = draft.number(field);
    if (!_imperial || value == null) return draft.text(field);
    if (field == 'weight_kg') {
      return NutritionCalculator.kgToPounds(value).toStringAsFixed(2);
    }
    if (field == 'height_cm') {
      return NutritionCalculator.cmToInches(value).toStringAsFixed(2);
    }
    return draft.text(field);
  }

  String _canonicalValue(String input) {
    final value = double.tryParse(input.replaceAll(',', '.'));
    if (!_imperial || value == null) return input;
    if (field == 'weight_kg') return '${NutritionCalculator.poundsToKg(value)}';
    if (field == 'height_cm') return '${NutritionCalculator.inchesToCm(value)}';
    return input;
  }

  String? get _validationMessage {
    if (draft.text(field).isEmpty) return null;
    final error = draft.fieldError(field);
    if (error == null || !_imperial) return error;
    return switch (field) {
      'weight_kg' => 'Ingresa un peso entre 44.1 y 881.8 lb.',
      'height_cm' => 'Ingresa una altura entre 39.4 y 98.4 pulgadas.',
      _ => error,
    };
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: TextFormField(
      key: ValueKey(
        draft.text('units') == 'imperial'
            ? '${draft.step}:$field:imperial'
            : '${draft.step}:$field',
      ),
      initialValue: _displayValue,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(switch (field) {
          'weight_kg' => Icons.monitor_weight_outlined,
          'height_cm' => Icons.straighten,
          'age' => Icons.cake_outlined,
          'limitations' => Icons.health_and_safety_outlined,
          _ => Icons.edit_note,
        }),
        counterText: '',
        helperText: helper,
        helperMaxLines: 3,
        errorText: _validationMessage,
      ),
      maxLines: lines,
      maxLength: numeric ? 8 : 500,
      keyboardType: numeric
          ? const TextInputType.numberWithOptions(decimal: true)
          : TextInputType.text,
      onChanged: (value) => onChange(field, _canonicalValue(value)),
    ),
  );
}

class DraftSummary extends StatelessWidget {
  const DraftSummary({super.key, required this.draft});
  final OnboardingDraft draft;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        'Objetivo: ${NutritionCalculator.goals[draft.text('goal')] ?? draft.text('goal')}',
      ),
      Text(
        'Peso: ${draft.number('weight_kg')?.toStringAsFixed(1) ?? '—'} kg · Talla: ${draft.number('height_cm')?.toStringAsFixed(1) ?? '—'} cm',
      ),
      Text('Edad: ${draft.text('age')} · Días: ${draft.text('days_per_week')}'),
      Text(
        'Experiencia: ${OnboardingDraft.levels[draft.text('level')] ?? draft.text('level')}',
      ),
      if (draft.text('training_status').isNotEmpty)
        Text(
          'Estado actual: ${OnboardingDraft.trainingStatuses[draft.text('training_status')] ?? 'Por revisar'}',
        ),
      if (draft.simplified)
        Text(
          'Propuesta de entrenamiento: ${const {"full_body": "Cuerpo completo", "upper_lower": "Torso y piernas", "ppl": "Empuje, tirón y piernas"}[draft.suggestedTrainingMode]}.',
        ),
      if (draft.text('session_minutes').isNotEmpty)
        Text('Tiempo por sesión: ${draft.text('session_minutes')} minutos'),
      Text(
        'Alimentación: ${dietLabels[draft.text('diet_mode')] ?? draft.text('diet_mode')}',
      ),
      if (draft.list('excluded_allergens').isNotEmpty)
        Text(
          'Prefiero evitar: ${_labels(draft.list('excluded_allergens'), avoidLabels)}',
        ),
      Text('Alergias: ${_allergies(draft)}'),
      const SizedBox(height: 16),
      for (final day in draft.trainingSchedule.entries)
        Text(
          '${OnboardingDraft.weekdays[day.key]} · ${const {'manana': 'Mañana', 'tarde': 'Tarde', 'noche': 'Noche'}[day.value] ?? 'Elige un horario'}',
        ),
      CaloriePreview(draft: draft),
      const Text('Puedes volver atrás para corregir tus respuestas.'),
    ],
  );
}
