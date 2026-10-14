import 'onboarding_visuals.dart';

import 'package:flutter/material.dart';

import '../../../../core/models/onboarding_draft.dart';

class OnboardingFields extends StatelessWidget {
  const OnboardingFields({
    super.key,
    required this.draft,
    required this.onChange,
  });
  final OnboardingDraft draft;
  final void Function(String, Object?) onChange;

  @override
  Widget build(BuildContext context) => switch (draft.step) {
    0 => const Text(
      'Vamos a conocer tus objetivos y preferencias. Puedes salir y continuar donde quedaste. Las respuestas se guardan en este dispositivo y se sincronizan con tu cuenta.',
    ),
    1 => Choices(
      field: 'goal',
      values: const {
        'grasa': 'Reducir grasa',
        'musculo': 'Ganar músculo',
        'mantener': 'Mantener',
        'rendimiento': 'Rendimiento',
        'salud': 'Bienestar',
      },
      draft: draft,
      onChange: onChange,
    ),
    2 => Column(
      children: [
        AnswerField(
          field: 'weight_kg',
          label: 'Peso (kg)',
          draft: draft,
          onChange: onChange,
          numeric: true,
        ),
        AnswerField(
          field: 'height_cm',
          label: 'Talla (cm)',
          draft: draft,
          onChange: onChange,
          numeric: true,
        ),
        AnswerField(
          field: 'age',
          label: 'Edad (años)',
          draft: draft,
          onChange: onChange,
          numeric: true,
        ),
        Choices(
          field: 'sex',
          values: const {'masculino': 'Masculino', 'femenino': 'Femenino'},
          draft: draft,
          onChange: onChange,
        ),
        const Text(
          'Este dato se utiliza en la ecuación metabólica; el resultado es una estimación.',
        ),
      ],
    ),
    3 => Choices(
      field: 'train_mode',
      values: const {
        'full_body': 'Cuerpo completo',
        'upper_lower': 'Torso / pierna',
        'ppl': 'Push / pull / legs',
      },
      draft: draft,
      onChange: onChange,
    ),
    4 => Choices(
      field: 'level',
      values: const {
        'principiante': 'Principiante',
        'intermedio': 'Intermedio',
        'avanzado': 'Avanzado',
      },
      draft: draft,
      onChange: onChange,
    ),
    5 => Choices(
      field: 'days_per_week',
      values: const {
        '2': '2 días',
        '3': '3 días',
        '4': '4 días',
        '5': '5 días',
        '6': '6 días',
      },
      draft: draft,
      onChange: onChange,
    ),
    6 => Choices(
      field: 'focus_zones',
      values: const {
        'pecho': 'Pecho',
        'espalda': 'Espalda',
        'hombros': 'Hombros',
        'brazos': 'Brazos',
        'core': 'Core',
        'piernas': 'Piernas',
      },
      draft: draft,
      onChange: onChange,
      multiple: true,
    ),
    7 => Column(
      children: [
        AnswerField(
          field: 'limitations',
          label: 'Lesiones, dolor o limitaciones (opcional)',
          draft: draft,
          onChange: onChange,
          lines: 3,
        ),
        SwitchListTile(
          title: const Text('Necesito revisión profesional'),
          subtitle: const Text(
            'Embarazo, condición médica o indicación de un profesional.',
          ),
          value: draft.answers['professional_review'] == true,
          onChanged: (value) => onChange('professional_review', value),
        ),
      ],
    ),
    8 => Choices(
      field: 'diet_mode',
      values: const {
        'omnivora': 'Omnívora',
        'vegetariana': 'Vegetariana',
        'vegana': 'Vegana',
      },
      draft: draft,
      onChange: onChange,
    ),
    9 => Choices(
      field: 'pantry',
      values: const {
        'pollo': 'Pollo',
        'huevo': 'Huevos',
        'arroz': 'Arroz',
        'avena': 'Avena',
        'quinua': 'Quinua',
        'lenteja': 'Lentejas',
        'palta': 'Palta',
        'fruta': 'Frutas',
        'verdura': 'Verduras',
        'leche': 'Lácteos',
      },
      draft: draft,
      onChange: onChange,
      multiple: true,
    ),
    10 => Column(
      children: [
        Choices(
          field: 'allergens',
          values: const {
            'gluten': 'Gluten / trigo',
            'leche': 'Leche',
            'huevo': 'Huevo',
            'mani': 'Maní',
            'nueces': 'Frutos secos',
            'soya': 'Soya',
            'pescado': 'Pescado',
            'mariscos': 'Mariscos',
          },
          draft: draft,
          onChange: onChange,
          multiple: true,
        ),
        AnswerField(
          field: 'allergies',
          label: 'Otras alergias (opcional)',
          draft: draft,
          onChange: onChange,
          lines: 2,
        ),
        CheckboxListTile(
          title: const Text(
            'Revisé mis alergias; si no marqué ninguna, no tengo alergias conocidas.',
          ),
          value: draft.answers['allergies_confirmed'] == true,
          onChanged: (value) => onChange('allergies_confirmed', value == true),
        ),
      ],
    ),
    11 => DraftSummary(draft: draft),
    _ => Column(
      children: [
        const Text(
          'Guardaremos tus respuestas y prepararemos tu plan con el catálogo disponible. Si necesitas revisión profesional, tu plan quedará pendiente de esa revisión.',
        ),
        CheckboxListTile(
          value: draft.answers['ai_consent'] == true,
          onChanged: (value) => onChange('ai_consent', value == true),
          title: const Text(
            'Usar IA externa para organizar mi rutina (opcional)',
          ),
          subtitle: const Text(
            'Permito enviar objetivo, experiencia, días y zonas de entrenamiento al proveedor de IA. No se envían mi nombre, correo, medidas ni limitaciones. Puedo usar las plantillas sin aceptar.',
          ),
        ),
      ],
    ),
  };
}

class Choices extends StatelessWidget {
  const Choices({
    super.key,
    required this.field,
    required this.values,
    required this.draft,
    required this.onChange,
    this.multiple = false,
  });
  final String field;
  final Map<String, String> values;
  final OnboardingDraft draft;
  final void Function(String, Object?) onChange;
  final bool multiple;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final columns =
          constraints.maxWidth >= 340 &&
              MediaQuery.textScalerOf(context).scale(16) <= 20 &&
              field != 'goal' &&
              field != 'train_mode'
          ? 2
          : 1;
      return Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          for (final entry in values.entries)
            SizedBox(
              width: (constraints.maxWidth - (columns - 1) * 12) / columns,
              child: QuestionChoiceCard(
                label: entry.value,
                subtitle: field == 'goal'
                    ? const {
                        'grasa': 'Cambiar tu composición corporal',
                        'musculo': 'Desarrollar fuerza y masa muscular',
                        'mantener': 'Conservar tu forma y tus hábitos',
                        'rendimiento': 'Mejorar tu capacidad de entrenamiento',
                        'salud': 'Moverte más y sentirte mejor',
                      }[entry.key]
                    : field == 'train_mode'
                    ? const {
                        'full_body': 'Trabaja todas las zonas en cada sesión',
                        'upper_lower': 'Alterna torso y piernas',
                        'ppl': 'Alterna empuje, tirón y piernas',
                      }[entry.key]
                    : null,
                selected: multiple
                    ? draft.list(field).contains(entry.key)
                    : draft.text(field) == entry.key,
                multiple: multiple,
                onTap: () {
                  if (!multiple) {
                    onChange(field, entry.key);
                    return;
                  }
                  final next = draft.list(field);
                  if (next.contains(entry.key)) {
                    next.remove(entry.key);
                  } else {
                    next.add(entry.key);
                  }
                  onChange(field, next);
                },
              ),
            ),
        ],
      );
    },
  );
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
  });
  final String field, label;
  final OnboardingDraft draft;
  final void Function(String, Object?) onChange;
  final bool numeric;
  final int lines;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: TextFormField(
      key: ValueKey('${draft.step}:$field'),
      initialValue: draft.text(field),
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
      ),
      maxLines: lines,
      maxLength: numeric ? 8 : 500,
      keyboardType: numeric
          ? const TextInputType.numberWithOptions(decimal: true)
          : TextInputType.text,
      onChanged: (value) => onChange(field, value),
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
        'Objetivo: ${const {'grasa': 'Reducir grasa', 'musculo': 'Ganar músculo', 'mantener': 'Mantener', 'rendimiento': 'Rendimiento', 'salud': 'Bienestar'}[draft.text('goal')] ?? draft.text('goal')}',
      ),
      Text(
        'Peso: ${draft.text('weight_kg')} kg · Talla: ${draft.text('height_cm')} cm',
      ),
      Text('Edad: ${draft.text('age')} · Días: ${draft.text('days_per_week')}'),
      Text('Experiencia: ${draft.text('level')}'),
      Text('Alimentación: ${draft.text('diet_mode')}'),
      Text(
        'Alergias: ${draft.list('allergens').join(', ')} ${draft.text('allergies')}',
      ),
      const SizedBox(height: 16),
      const Text('Puedes volver atrás para corregir tus respuestas.'),
    ],
  );
}
