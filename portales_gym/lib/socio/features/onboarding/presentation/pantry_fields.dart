import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/models/onboarding_draft.dart';
import '../../nutrition/nutrition_extras.dart';

class PantryFields extends ConsumerStatefulWidget {
  const PantryFields({super.key, required this.draft, required this.onChange});
  final OnboardingDraft draft;
  final void Function(String, Object?) onChange;
  @override
  ConsumerState<PantryFields> createState() => _PantryFieldsState();
}

class _PantryFieldsState extends ConsumerState<PantryFields> {
  String _search = '';
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SwitchListTile(
        title: const Text('Usar solo lo que tengo'),
        subtitle: const Text(
          'Actívalo después de marcar todos los ingredientes disponibles, incluidos aceite y condimentos. Si faltan ingredientes, te diremos cuáles agregar.',
        ),
        value: widget.draft.answers['pantry_strict'] == true,
        onChanged: (v) => widget.onChange('pantry_strict', v),
      ),
      TextField(
        decoration: const InputDecoration(
          labelText: 'Buscar ingrediente',
          prefixIcon: Icon(Icons.search),
        ),
        onChanged: (v) => setState(() => _search = v.toLowerCase()),
      ),
      ref
          .watch(pantryFoodsProvider)
          .when(
            loading: () => const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (_, _) => TextButton(
              onPressed: () => ref.invalidate(pantryFoodsProvider),
              child: const Text('Reintentar ingredientes'),
            ),
            data: (foods) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final group
                    in foods.map((f) => f['food_group'] as String).toSet())
                  if (foods.any(
                    (f) =>
                        f['food_group'] == group &&
                        '${f['name']}'.toLowerCase().contains(_search),
                  ))
                    ExpansionTile(
                      initiallyExpanded: _search.isNotEmpty,
                      title: Text(group),
                      children: [
                        for (final food in foods.where(
                          (f) =>
                              f['food_group'] == group &&
                              '${f['name']}'.toLowerCase().contains(_search),
                        ))
                          CheckboxListTile(
                            title: Text('${food['name']}'),
                            value: widget.draft
                                .list('pantry_food_ids')
                                .contains(food['id']),
                            onChanged: (v) {
                              final next = widget.draft.list('pantry_food_ids');
                              if (v == true) {
                                next.add('${food['id']}');
                              } else {
                                next.remove(food['id']);
                              }
                              widget.onChange('pantry_food_ids', next);
                            },
                          ),
                      ],
                    ),
                Text(
                  '${widget.draft.list('pantry_food_ids').length} ingredientes seleccionados',
                ),
              ],
            ),
          ),
    ],
  );
}
