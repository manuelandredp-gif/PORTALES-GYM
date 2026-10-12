import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/models/nutrition.dart';
import 'nutrition_controller.dart';
import '../../../design_system/design_system.dart';

class NutritionScreen extends ConsumerWidget {
  const NutritionScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(nutritionControllerProvider)
      .when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(
          child: FilledButton(
            onPressed: () => ref.invalidate(nutritionControllerProvider),
            child: const Text('No se pudo cargar. Reintentar'),
          ),
        ),
        data: (state) => MobilePage(
          children: [
            const MobileHeading(
              title: 'Tu alimentación',
              description: 'Comidas y porciones según tu elección, con recetas para prepararlas.',
            ),
            if (state.message != null) Text(state.message!),
            if (state.plan == null)
              const MobileEmptyState(
                icon: Icons.restaurant_menu,
                title: 'Comer bien, a tu medida',
                detail: 'Prepara tu plan con recetas compatibles con tus preferencias y alergias.',
              ),
            if (state.plan != null) ...[
              NutritionTotals(plan: state.plan!),
              const SizedBox(height: 20),
              Text(
                'Tus comidas',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 16),
              for (final meal in state.plan!.meals)
                MobileActionRow(
                  icon: Icons.restaurant_outlined,
                  title: meal.recipe.name,
                  detail:
                      '${_mealName(meal.type)}: ${meal.kcal.toStringAsFixed(0)} kcal, ${meal.recipe.minutes} min',
                  onTap: () => context.push('/nutricion/comida/${meal.id}'),
                ),
            ],
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: state.busy
                  ? null
                  : () => unawaited(
                      ref.read(nutritionControllerProvider.notifier).generate(),
                    ),
              icon: const Icon(Icons.restaurant_menu),
              label: Text(
                state.busy
                    ? 'Preparando…'
                    : state.plan == null
                    ? 'Preparar mi plan'
                    : 'Actualizar mi plan',
              ),
            ),
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed: () => context.push('/recetas'),
              child: const Text('Explorar recetas y preparación'),
            ),
          ],
        ),
      );
}

class NutritionTotals extends StatelessWidget {
  const NutritionTotals({super.key, required this.plan});
  final NutritionPlan plan;
  @override
  Widget build(BuildContext context) =>
      MobileFeaturePanel(calm: true, child: _NutritionNumbers(plan: plan));
}

class _NutritionNumbers extends StatelessWidget {
  const _NutritionNumbers({required this.plan});
  final NutritionPlan plan;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        '${plan.actualKcal.toStringAsFixed(0)} kcal',
        style: Theme.of(context).textTheme.displaySmall,
      ),
      const SizedBox(height: 8),
      const Text('En las comidas de este plan'),
      const SizedBox(height: 24),
      Wrap(
        spacing: 16,
        runSpacing: 16,
        children: [
          _MacroAmount(label: 'Proteína', value: plan.actualProtein),
          _MacroAmount(label: 'Carbohidratos', value: plan.actualCarbs),
          _MacroAmount(label: 'Grasas', value: plan.actualFat),
        ],
      ),
      const SizedBox(height: 16),
      ExpansionTile(
        tilePadding: EdgeInsets.zero,
        childrenPadding: const EdgeInsets.only(bottom: 12),
        title: const Text('Objetivos diarios estimados'),
        children: [
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              '${plan.targetKcal.toStringAsFixed(0)} kcal\nProteína ${plan.targetProtein.toStringAsFixed(1)} g\nCarbohidratos ${plan.targetCarbs.toStringAsFixed(1)} g\nGrasas ${plan.targetFat.toStringAsFixed(1)} g',
            ),
          ),
        ],
      ),
      const SizedBox(height: 12),
      Text(
        'Revisa el plan con tu nutricionista.',
        style: Theme.of(context).textTheme.bodySmall,
      ),
    ],
  );
}

class _MacroAmount extends StatelessWidget {
  const _MacroAmount({required this.label, required this.value});
  final String label;
  final double value;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: Theme.of(context).textTheme.bodySmall),
      Text(
        '${value.toStringAsFixed(1)} g',
        style: Theme.of(context).textTheme.headlineSmall,
      ),
    ],
  );
}

class MealDetailScreen extends ConsumerWidget {
  const MealDetailScreen({super.key, required this.mealId});
  final String mealId;
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(title: const Text('Tu comida')),
    body: ref
        .watch(nutritionControllerProvider)
        .when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) =>
              const Center(child: Text('No se pudo cargar la comida.')),
          data: (value) {
            final meals =
                value.plan?.meals.where((meal) => meal.id == mealId).toList() ??
                [];
            if (meals.isEmpty) {
              return const Center(
                child: Text('Esta comida ya no pertenece al plan activo.'),
              );
            }
            final meal = meals.single;
            return MobilePage(
              children: [
                Text(
                  meal.recipe.name,
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                Text(
                  '${meal.kcal.toStringAsFixed(0)} kcal · P ${meal.protein.toStringAsFixed(1)} g · C ${meal.carbs.toStringAsFixed(1)} g · G ${meal.fat.toStringAsFixed(1)} g',
                ),
                const SizedBox(height: 20),
                RecipePreparation(
                  recipe: meal.recipe,
                  multiplier: meal.multiplier,
                ),
                const SizedBox(height: 20),
                if (value.message != null) Text(value.message!),
                Text(
                  'Sustituir por una receta compatible',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                ref
                    .watch(recipeRecommendationsProvider(meal.type))
                    .when(
                      loading: () => const LinearProgressIndicator(),
                      error: (_, _) =>
                          const Text('No se pudieron cargar las alternativas.'),
                      data: (recipes) => Column(
                        children: [
                          for (final recipe in recipes.where(
                            (r) => r.id != meal.recipe.id,
                          ))
                            ListTile(
                              title: Text(recipe.name),
                              subtitle: Text(
                                '${recipe.kcal.toStringAsFixed(0)} kcal por porción base',
                              ),
                              trailing: const Icon(Icons.swap_horiz),
                              onTap: value.busy
                                  ? null
                                  : () => unawaited(
                                      ref
                                          .read(
                                            nutritionControllerProvider
                                                .notifier,
                                          )
                                          .substitute(mealId, recipe.id),
                                    ),
                            ),
                        ],
                      ),
                    ),
              ],
            );
          },
        ),
  );
}

class RecipePreparation extends StatelessWidget {
  const RecipePreparation({
    super.key,
    required this.recipe,
    this.multiplier = 1,
  });
  final Recipe recipe;
  final double multiplier;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text('Ingredientes', style: Theme.of(context).textTheme.titleLarge),
      for (final ingredient in recipe.ingredients)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Text(
            '• ${ingredient.name}: ${(ingredient.grams * multiplier).toStringAsFixed(1)} g',
          ),
        ),
      const SizedBox(height: 16),
      Text('Cómo preparar', style: Theme.of(context).textTheme.titleLarge),
      for (var i = 0; i < recipe.instructions.length; i++)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Text('${i + 1}. ${recipe.instructions[i]}'),
        ),
      const SizedBox(height: 16),
      const Text(
        'Pesa según el estado indicado: crudo y cocido no son intercambiables. Las kcal son estimaciones; registra el aceite, las salsas y otros ingredientes que añadas.',
      ),
      for (final source in recipe.ingredients.map((i) => i.source).toSet())
        SelectableText(source, style: Theme.of(context).textTheme.bodySmall),
    ],
  );
}

String _mealName(String type) => switch (type) {
  'desayuno' => 'Desayuno',
  'almuerzo' => 'Almuerzo',
  'cena' => 'Cena',
  'snack' => 'Entre comidas',
  _ => type,
};
