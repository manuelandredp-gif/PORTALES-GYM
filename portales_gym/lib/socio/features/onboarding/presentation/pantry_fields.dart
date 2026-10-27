import 'package:flutter/material.dart';

import '../../../../core/models/onboarding_draft.dart';
import '../../nutrition/pantry_food_picker.dart';

class PantryFields extends StatelessWidget {
  const PantryFields({super.key, required this.draft, required this.onChange});
  final OnboardingDraft draft;
  final void Function(String, Object?) onChange;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Text(
        'Marca los alimentos que tienes en casa. Puedes elegir varios grupos y cambiar tu despensa más adelante.',
      ),
      SwitchListTile(
        title: const Text('Usar solo lo que tengo'),
        subtitle: const Text(
          'Si lo activas, incluye también aceites y condimentos. En modo flexible prepararemos la lista de lo que falte.',
        ),
        value: draft.answers['pantry_strict'] == true,
        onChanged: (value) => onChange('pantry_strict', value),
      ),
      PantryFoodPicker(
        selectedIds: draft.list('pantry_food_ids').toSet(),
        onToggle: (id, selected) {
          final ids = draft.list('pantry_food_ids').toSet();
          if (selected) {
            ids.add(id);
          } else {
            ids.remove(id);
          }
          onChange('pantry_food_ids', ids.toList());
        },
      ),
    ],
  );
}
