import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/nutrition.dart';
import 'nutrition_extras.dart';

class MealCompletion extends ConsumerStatefulWidget {
  const MealCompletion({super.key, required this.meal, required this.date});
  final PlannedMeal meal;
  final String date;
  @override
  ConsumerState<MealCompletion> createState() => _MealCompletionState();
}

class _MealCompletionState extends ConsumerState<MealCompletion> {
  bool _saving = false;
  Future<void> _save(bool selected) async {
    final repo = ref.read(nutritionExtrasRepositoryProvider);
    if (repo == null) return;
    setState(() => _saving = true);
    final result = await repo.completeMeal(
      widget.date,
      '${widget.meal.id}:${widget.meal.recipe.id}',
      selected,
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (result.esExito) {
      ref.invalidate(completedMealsProvider(widget.date));
    } else {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(result.falloOnull!.mensaje)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final done = ref.watch(completedMealsProvider(widget.date));
    return CheckboxListTile(
      contentPadding: EdgeInsets.zero,
      title: const Text('Ya comí esta receta'),
      subtitle: const Text('Registro personal en este dispositivo'),
      value:
          done.value?.contains('${widget.meal.id}:${widget.meal.recipe.id}') ==
          true,
      onChanged: _saving || !done.hasValue ? null : (v) => _save(v == true),
    );
  }
}
