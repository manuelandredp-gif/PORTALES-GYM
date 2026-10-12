import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/models/nutrition.dart';
import 'nutrition_controller.dart';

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
        data: (state) => ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Text(
              'Tu alimentación',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const Text(
              'Recetas y cantidades calculadas con datos del INS. Objetivos estimados según tu elección.',
            ),
            const SizedBox(height: 16),
            if (state.message != null) Text(state.message!),
            if (state.plan == null)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Text(
                  'Aún no tienes un plan. Prepáralo con las recetas compatibles con tu dieta y alergias.',
                ),
              ),
            if (state.plan != null) ...[
              NutritionTotals(plan: state.plan!),
              const SizedBox(height: 20),
              for (final meal in state.plan!.meals)
                Card(
                  child: ListTile(
                    title: Text(
                      '${meal.type.toUpperCase()} · ${meal.recipe.name}',
                    ),
                    subtitle: Text(
                      '${meal.kcal.toStringAsFixed(0)} kcal · ${meal.recipe.minutes} min',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.push('/nutricion/comida/${meal.id}'),
                  ),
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
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${plan.actualKcal.toStringAsFixed(0)} kcal en las comidas',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          Text('Objetivo estimado: ${plan.targetKcal.toStringAsFixed(0)} kcal'),
          const SizedBox(height: 12),
          Wrap(
            spacing: 20,
            runSpacing: 8,
            children: [
              Text('Proteína ${plan.actualProtein.toStringAsFixed(1)} g'),
              Text('Carbohidratos ${plan.actualCarbs.toStringAsFixed(1)} g'),
              Text('Grasas ${plan.actualFat.toStringAsFixed(1)} g'),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Metas: P ${plan.targetProtein.toStringAsFixed(1)} · C ${plan.targetCarbs.toStringAsFixed(1)} · G ${plan.targetFat.toStringAsFixed(1)} g',
          ),
          Text(
            'Regla ${plan.policyId}, versión ${plan.policyVersion}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    ),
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
            return ListView(
              padding: const EdgeInsets.all(24),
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
