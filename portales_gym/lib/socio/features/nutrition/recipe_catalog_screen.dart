import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/models/nutrition.dart';
import 'nutrition_controller.dart';
import 'nutrition_screen.dart';

class RecipeCatalogScreen extends ConsumerStatefulWidget {
  const RecipeCatalogScreen({super.key});
  @override
  ConsumerState<RecipeCatalogScreen> createState() =>
      _RecipeCatalogScreenState();
}

class _RecipeCatalogScreenState extends ConsumerState<RecipeCatalogScreen> {
  String _search = '';
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Recetario')),
    body: ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const Text(
          'Consulta ingredientes y preparación. En tu plan se aplican tus preferencias y alergias.',
        ),
        const SizedBox(height: 16),
        TextField(
          decoration: const InputDecoration(
            labelText: 'Buscar receta',
            prefixIcon: Icon(Icons.search),
          ),
          onChanged: (value) => setState(() => _search = value.toLowerCase()),
        ),
        const SizedBox(height: 16),
        ref
            .watch(recipeCatalogProvider)
            .when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, _) => FilledButton(
                onPressed: () => ref.invalidate(recipeCatalogProvider),
                child: const Text('Reintentar carga del catálogo'),
              ),
              data: (recipes) => Column(
                children: [
                  for (final recipe in recipes.where(
                    (r) => r.name.toLowerCase().contains(_search),
                  ))
                    Card(
                      child: ListTile(
                        title: Text(recipe.name),
                        subtitle: Text(
                          '${recipe.kcal.toStringAsFixed(0)} kcal · ${recipe.minutes} min${recipe.vegan
                              ? ' · Vegana'
                              : recipe.vegetarian
                              ? ' · Vegetariana'
                              : ''}',
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => context.push('/recetas/${recipe.id}'),
                      ),
                    ),
                ],
              ),
            ),
      ],
    ),
  );
}

final recipeDetailProvider = FutureProvider.autoDispose.family<Recipe, String>((
  ref,
  id,
) async {
  final result = await ref.watch(nutritionRepositoryProvider).recipe(id);
  if (result.falloOnull != null) throw result.falloOnull!;
  return result.valorOnull!;
});

class RecipeDetailScreen extends ConsumerWidget {
  const RecipeDetailScreen({super.key, required this.recipeId});
  final String recipeId;
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(title: const Text('Preparación')),
    body: ref
        .watch(recipeDetailProvider(recipeId))
        .when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) =>
              const Center(child: Text('La receta no está disponible.')),
          data: (recipe) => ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Text(
                recipe.name,
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              Text(
                '${recipe.kcal.toStringAsFixed(0)} kcal por porción base · ${recipe.minutes} min',
              ),
              const SizedBox(height: 20),
              RecipePreparation(recipe: recipe),
            ],
          ),
        ),
  );
}
