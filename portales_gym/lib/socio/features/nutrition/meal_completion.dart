import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/nutrition.dart';
import '../../widgets/member_reference_layout.dart';
import 'nutrition_extras.dart';

String mealCompletionKey(PlannedMeal meal) => '${meal.id}:${meal.recipe.id}';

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
      mealCompletionKey(widget.meal),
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
    final selected =
        done.value?.contains(mealCompletionKey(widget.meal)) ?? false;
    final style = MemberReference(context);
    final toggle = _saving || !done.hasValue ? null : () => _save(!selected);
    return Semantics(
      checked: selected,
      enabled: toggle != null,
      button: true,
      child: Tooltip(
        message: selected ? 'Quitar marca de comida' : 'Ya comí esta receta',
        child: InkWell(
          onTap: toggle,
          child: Center(
            child: Icon(
              selected ? Icons.check_circle : Icons.radio_button_unchecked,
              size: style.unit(22),
              color: selected ? const Color(0xFF52DB71) : style.muted,
            ),
          ),
        ),
      ),
    );
  }
}
