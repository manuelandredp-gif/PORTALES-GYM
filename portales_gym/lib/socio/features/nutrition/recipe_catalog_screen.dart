import 'recipe_photo.dart';

import 'package:flutter/material.dart';

import '../../../design_system/design_system.dart';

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
    body: GymBackdrop(
      child: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const MobileHeading(
                      title: 'Recetas para tu día',
                      description: 'Ingredientes y preparación paso a paso. Tu plan aplica tus preferencias y alergias.',
                    ),
                    TextField(
                      decoration: const InputDecoration(
                        labelText: 'Buscar receta',
                        prefixIcon: Icon(Icons.search),
                      ),
                      onChanged: (value) =>
                          setState(() => _search = value.toLowerCase()),
                    ),
                    const SizedBox(height: 16),
                  ],
                ),
              ),
            ),
            ref
                .watch(recipeCatalogProvider)
                .when(
                  loading: () => const SliverToBoxAdapter(
                    child: Center(child: CircularProgressIndicator()),
                  ),
                  error: (_, _) => SliverToBoxAdapter(
                    child: FilledButton(
                      onPressed: () => ref.invalidate(recipeCatalogProvider),
                      child: const Text('Reintentar carga del catálogo'),
                    ),
                  ),
                  data: (recipes) {
                    final filtered = recipes
                        .where((r) => r.name.toLowerCase().contains(_search))
                        .toList();
                    if (filtered.isEmpty) {
                      return const SliverToBoxAdapter(
                        child: Center(
                          child: Text('No se encontraron recetas.'),
                        ),
                      );
                    }
                    return SliverPadding(
                      padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
                      sliver: SliverList.builder(
                        itemCount: filtered.length,
                        itemBuilder: (context, index) {
                          final recipe = filtered[index];
                          return RecipePhotoCard(
                            key: ValueKey(recipe.id),
                            recipe: recipe,
                            detail:
                                '${recipe.kcal.toStringAsFixed(0)} kcal · ${recipe.minutes} min${recipe.vegan
                                    ? ' · Vegana'
                                    : recipe.vegetarian
                                    ? ' · Vegetariana'
                                    : ''}',
                            onTap: () => context.push('/recetas/${recipe.id}'),
                          );
                        },
                      ),
                    );
                  },
                ),
          ],
        ),
      ),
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
          data: (recipe) => MobilePage(
            children: [
              RecipeTitle(name: recipe.name),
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
