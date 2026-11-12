import 'onboarding_answer_fields.dart';
export 'onboarding_answer_fields.dart';
import 'pantry_fields.dart';
import 'onboarding_schedule.dart';
import 'onboarding_choices.dart';
export 'onboarding_choices.dart';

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
        'mantener': 'Mantener peso',
        'tonificar': 'Tonificar',
        'rendimiento': 'Rendimiento',
        'salud': 'Bienestar',
      },
      draft: draft,
      onChange: onChange,
    ),
    2 => Column(
      children: [
        Choices(
          field: 'units',
          values: const {'metric': 'kg / cm', 'imperial': 'lb / pulgadas'},
          draft: draft,
          onChange: onChange,
        ),
        const SizedBox(height: 16),
        AnswerField(
          field: 'weight_kg',
          label: draft.text('units') == 'imperial' ? 'Peso (lb)' : 'Peso (kg)',
          draft: draft,
          onChange: onChange,
          numeric: true,
        ),
        AnswerField(
          field: 'height_cm',
          label: draft.text('units') == 'imperial'
              ? 'Altura (pulgadas)'
              : 'Talla (cm)',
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
        const SizedBox(height: 16),
        CaloriePreview(draft: draft),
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
    5 => TrainingScheduleFields(draft: draft, onChange: onChange),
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
            'Embarazo, lactancia, condición médica o indicación de un profesional.',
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
    9 => PantryFields(draft: draft, onChange: onChange),
    10 => Column(
      children: [
        const Text('Ingredientes que prefieres evitar'),
        Choices(
          field: 'excluded_allergens',
          values: const {'gluten': 'Sin gluten', 'leche': 'Sin lácteos'},
          draft: draft,
          onChange: onChange,
          multiple: true,
        ),
        const SizedBox(height: 24),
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
