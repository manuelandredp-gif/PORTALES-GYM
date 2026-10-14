import 'package:flutter/material.dart';

import '../../../../core/models/onboarding_draft.dart';
import 'onboarding_visuals.dart';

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
                leadingIcon: field == 'goal'
                    ? const {
                        'grasa': Icons.local_fire_department_outlined,
                        'musculo': Icons.fitness_center,
                        'mantener': Icons.balance,
                        'tonificar': Icons.bolt,
                        'rendimiento': Icons.speed,
                        'salud': Icons.favorite_border,
                      }[entry.key]
                    : null,
                subtitle: field == 'goal'
                    ? const {
                            'grasa': 'Cambiar tu composición corporal',
                            'musculo': 'Desarrollar fuerza y masa muscular',
                            'mantener': 'Conservar tu forma y tus hábitos',
                            'tonificar':
                                'Combinar fuerza y hábitos consistentes',
                            'rendimiento':
                                'Mejorar tu capacidad de entrenamiento',
                            'salud': 'Moverte más y sentirte mejor',
                          }[entry.key]! +
                          (draft.text(field) == entry.key
                              ? '\nRevisa tu evolución en 4–8 semanas; los resultados varían.'
                              : '')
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
