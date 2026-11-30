import 'meal_completion.dart';
import 'shopping_list.dart';
import 'recipe_photo.dart';
import 'recipe_preparation.dart';
import 'nutrition_design.dart';
import 'recipe_actions.dart';
import 'recipe_presentation.dart';
import 'favorite_button.dart';
export 'recipe_preparation.dart' show RecipePreparation, RecipeTitle;
import 'meal_extras_editor.dart';
import 'nutrition_extras.dart';
import '../../../core/models/meal_extra.dart';
import '../../../core/errors/result.dart';
import '../../../data/providers.dart';
import '../../../core/errors/failure.dart';

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/models/nutrition.dart';
import '../../../data/feature_providers.dart';
import 'nutrition_controller.dart';
import 'nutrition_plan_review_panel.dart';
import '../../../design_system/design_system.dart';

class NutritionScreen extends ConsumerStatefulWidget {
  const NutritionScreen({super.key});
  @override
  ConsumerState<NutritionScreen> createState() => _NutritionScreenState();
}

class _NutritionScreenState extends ConsumerState<NutritionScreen> {
  DateTime? _selectedDate;
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _selectDate(DateTime date) {
    setState(() => _selectedDate = date);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  @override
  Widget build(BuildContext context) => NutritionTheme(
    child: Builder(
      builder: (context) => ref
          .watch(nutritionControllerProvider)
          .when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, _) => NutritionPage(
              children: [
                const SizedBox(height: 24),
                const MobileHeading(
                  title: 'Tu alimentación',
                  description: 'Consulta tu plan y las recetas de tu gimnasio.',
                ),
                MobileFeaturePanel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      CajaError(
                        mensaje: error is Failure
                            ? error.mensaje
                            : 'No pudimos cargar tus comidas.',
                      ),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: () =>
                            ref.invalidate(nutritionControllerProvider),
                        child: const Text('Reintentar'),
                      ),
                      TextButton(
                        onPressed: () => context.push('/recetas'),
                        child: const Text('Explorar recetas'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            data: (state) {
              final today = gymToday(
                ref.read(clockProvider),
                timezone:
                    ref.watch(memberContextProvider).value?.gymTimezone ??
                    'America/Lima',
              );
              final selection = _selectedDate;
              final selectedDate =
                  selection != null && isCurrentNutritionWeek(selection, today)
                  ? selection
                  : today;
              final start = nutritionDateKey(nutritionWeekStart(selectedDate));
              final additions = state.plan == null
                  ? null
                  : ref.watch(mealExtrasProvider(start));
              final plan = state.plan == null
                  ? null
                  : personalPlanForDate(
                      state.plan!,
                      selectedDate,
                      additions?.value ?? [],
                    );
              final day = state.plan?.day(selectedDate.weekday);
              final isToday = DateUtils.isSameDay(today, selectedDate);
              return NutritionPage(
                controller: _scroll,
                children: [
                  Text(
                    isToday
                        ? 'Qué comer hoy'
                        : 'Qué comer el ${MaterialLocalizations.of(context).formatFullDate(selectedDate)}',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  if (!isToday)
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: TextButton(
                        onPressed: () => _selectDate(today),
                        child: const Text('Volver a hoy'),
                      ),
                    ),
                  const SizedBox(height: 12),
                  if (state.message != null) Text(state.message!),
                  if (plan == null)
                    const MobileEmptyState(
                      icon: Icons.restaurant_menu,
                      title: 'Comer bien, a tu medida',
                      detail: 'Prepara tu plan con recetas compatibles con tus preferencias y alergias.',
                    ),
                  if (plan != null) ...[
                    for (final meal in plan.meals)
                      Column(
                        children: [
                          _MealRow(
                            meal: meal,
                            label:
                                day?['training'] == true && meal.type == 'snack'
                                ? 'Recuperación · ${day?['slot']}'
                                : _mealName(meal.type),
                            onTap: () => context.push(
                              '/nutricion/comida/${meal.id}?date=${nutritionDateKey(selectedDate)}',
                            ),
                          ),
                          // Debajo de su tarjeta: así se sabe a qué comida se refiere.
                          MealCompletion(
                            meal: meal,
                            date: nutritionDateKey(selectedDate),
                          ),
                          const SizedBox(height: 8),
                        ],
                      ),
                    if (additions?.isLoading == true)
                      const LinearProgressIndicator(
                        semanticsLabel: 'Consultando ingredientes extra',
                      ),
                    if (additions?.hasError == true)
                      _ExtrasLoadError(
                        onRetry: () =>
                            ref.invalidate(mealExtrasProvider(start)),
                      ),
                    const SizedBox(height: 16),
                    Text(
                      'Semana actual · ${MaterialLocalizations.of(context).formatShortDate(selectedDate)}',
                    ),
                    const SizedBox(height: 8),
                    _PlanWeek(
                      selected: selectedDate,
                      week: state.plan?.week ?? [],
                      onChanged: _selectDate,
                    ),
                    const SizedBox(height: 16),
                    NutritionPlanReviewPanel(plan: plan),
                    ShoppingList(plan: plan),
                  ],
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: state.busy
                        ? null
                        : () async {
                            if (plan != null &&
                                !await _confirm(
                                  context,
                                  title: '¿Actualizar tu plan?',
                                  body: 'Prepararemos un plan nuevo con tus datos actuales. Reemplazará al plan vigente, incluidas las recetas que cambiaste.',
                                  action: 'Actualizar',
                                )) {
                              return;
                            }
                            await ref
                                .read(nutritionControllerProvider.notifier)
                                .generate();
                          },
                    icon: const Icon(Icons.restaurant_menu),
                    label: Text(
                      state.busy
                          ? 'Preparando…'
                          : plan == null
                          ? 'Preparar mi plan'
                          : 'Actualizar mi plan',
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Revisa el plan con tu nutricionista.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 16),
                  OutlinedButton.icon(
                    onPressed: () => context.push('/recetas'),
                    icon: const Icon(Icons.menu_book_outlined),
                    label: const Text('Explorar recetas'),
                  ),
                  TextButton.icon(
                    onPressed: () => context.push('/despensa'),
                    icon: const Icon(Icons.kitchen_outlined),
                    label: const Text('Mis alimentos disponibles'),
                  ),
                ],
              );
            },
          ),
    ),
  );
}

/// El calendario consulta la misma plantilla diaria vigente; no muestra registros de consumo ni planes históricos.
class _PlanWeek extends StatelessWidget {
  const _PlanWeek({
    required this.selected,
    required this.onChanged,
    this.week = const [],
  });
  final List<Map<String, dynamic>> week;
  final DateTime selected;
  final ValueChanged<DateTime> onChanged;
  @override
  Widget build(BuildContext context) {
    final first = DateTime(
      selected.year,
      selected.month,
      selected.day,
    ).subtract(Duration(days: selected.weekday - 1));
    final theme = Theme.of(context);
    final scaler = MediaQuery.textScalerOf(context);
    final minWidth = (scaler.scale(22) + 24).clamp(48.0, double.infinity);
    return SizedBox(
      height: scaler.scale(20) * 2 + (week.isEmpty ? 20 : 40),
      // Los 7 días ocupan todo el ancho; con letra grande se desplaza.
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = ((constraints.maxWidth - 6 * 4) / 7).clamp(
            minWidth,
            double.infinity,
          );
          return ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: 7,
            separatorBuilder: (_, _) => const SizedBox(width: 4),
            itemBuilder: (context, index) {
              final date = first.add(Duration(days: index));
              final active =
                  date.day == selected.day && date.month == selected.month;
              final ink = active
                  ? theme.colorScheme.onPrimary
                  : theme.colorScheme.onSurfaceVariant;
              return Semantics(
                selected: active,
                label:
                    'Ver plan vigente el ${date.day}/${date.month}/${date.year}',
                child: SizedBox(
                  width: width,
                  child: FilledButton(
                    onPressed: () => onChanged(date),
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.all(8),
                      minimumSize: const Size(48, 48),
                      backgroundColor: active
                          ? theme.colorScheme.primary
                          : theme.colorScheme.surface,
                      foregroundColor: ink,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          const ['L', 'M', 'M', 'J', 'V', 'S', 'D'][index],
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: ink,
                          ),
                        ),
                        const SizedBox(height: 6),
                        if (week.isNotEmpty)
                          Icon(
                            week
                                        .where(
                                          (d) => d['weekday'] == date.weekday,
                                        )
                                        .firstOrNull?['training'] ==
                                    true
                                ? Icons.fitness_center
                                : Icons.hotel_outlined,
                            size: 14,
                            color: ink,
                          ),
                        Text(
                          '${date.day}',
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: ink,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _MealRow extends StatelessWidget {
  const _MealRow({
    required this.meal,
    required this.label,
    required this.onTap,
  });
  final PlannedMeal meal;
  final String label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: theme.colorScheme.outlineVariant),
      ),
      child: InkWell(
        onTap: onTap,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: 112,
                child: RecipePhoto(recipe: meal.recipe, height: 112),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        label,
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: theme.colorScheme.primary,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        meal.recipe.name,
                        maxLines: 3,
                        style: theme.textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${meal.kcal.round()} kcal · ${meal.recipe.minutes} min',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ),
              const Padding(
                padding: EdgeInsets.only(right: 8),
                child: Icon(Icons.chevron_right),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class MealDetailScreen extends ConsumerWidget {
  const MealDetailScreen({super.key, required this.mealId, this.date});
  final String mealId;
  final DateTime? date;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = gymToday(
      ref.read(clockProvider),
      timezone:
          ref.read(memberContextProvider).value?.gymTimezone ?? 'America/Lima',
    );
    final selectedDate = date ?? today;
    if (!isCurrentNutritionWeek(selectedDate, today)) {
      return Scaffold(
        appBar: AppBar(title: const Text('Tu comida')),
        body: const Center(
          child: Text(
            'Esta fecha está fuera de la semana actual. Abre Comidas para consultar el plan vigente.',
          ),
        ),
      );
    }
    final start = nutritionDateKey(nutritionWeekStart(selectedDate));
    return NutritionTheme(
      child: Builder(
        builder: (context) => Scaffold(
          appBar: AppBar(title: const Text('Tu comida')),
          body: ref
              .watch(nutritionControllerProvider)
              .when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (_, _) =>
                    const Center(child: Text('No se pudo cargar la comida.')),
                data: (value) {
                  final additions = ref.watch(mealExtrasProvider(start));
                  final plan = value.plan == null
                      ? null
                      : personalPlanForDate(
                          value.plan!,
                          selectedDate,
                          additions.value ?? [],
                        );
                  final meals =
                      plan?.meals.where((meal) => meal.id == mealId).toList() ??
                      [];
                  if (meals.isEmpty) {
                    return const Center(
                      child: Text(
                        'Esta comida ya no pertenece al plan activo.',
                      ),
                    );
                  }
                  final meal = meals.first;
                  return NutritionPage(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          FavoriteButton(recipeId: meal.recipe.id),
                          RecipeShareButton(
                            data: RecipePresentation(
                              meal.recipe,
                              multiplier: meal.multiplier,
                              meal: meal,
                            ),
                          ),
                        ],
                      ),
                      RecipePreparation(
                        recipe: meal.recipe,
                        multiplier: meal.multiplier,
                        meal: meal,
                        customization: ExpansionTile(
                          title: const Text('Ingredientes extra'),
                          subtitle: Text(
                            '${meal.extras.length} añadidos · ${nutritionDateKey(selectedDate)}',
                          ),
                          leading: const Icon(Icons.add_circle_outline),
                          children: [
                            if (additions.isLoading)
                              const LinearProgressIndicator(),
                            if (additions.hasError)
                              _ExtrasLoadError(
                                onRetry: () =>
                                    ref.invalidate(mealExtrasProvider(start)),
                              )
                            else if (additions.hasValue)
                              MealExtrasEditor(
                                key: ValueKey(
                                  '${plan!.id}:$mealId:${nutritionDateKey(selectedDate)}',
                                ),
                                meal: meal,
                                otherMealsKcal: plan.actualKcal - meal.kcal,
                                targetKcal: plan.targetKcal,
                                onReload: () {
                                  ref.invalidate(nutritionControllerProvider);
                                  ref.invalidate(mealExtrasProvider(start));
                                },
                                onSave: (extras) async {
                                  final uid = ref
                                      .read(identidadSesionProvider)
                                      .value;
                                  final repo = ref.read(
                                    nutritionExtrasRepositoryProvider,
                                  );
                                  if (uid == null || repo == null) {
                                    return const Fallo(SesionNecesaria());
                                  }
                                  final result = await repo.saveMealExtras(
                                    planId: plan.id,
                                    date: nutritionDateKey(selectedDate),
                                    mealId: mealId,
                                    recipeId: meal.recipe.id,
                                    extras: extras,
                                  );
                                  if (!context.mounted) {
                                    return const Fallo(SesionNecesaria());
                                  }
                                  if (ref.read(identidadSesionProvider).value !=
                                      uid) {
                                    return const Fallo(SesionNecesaria());
                                  }
                                  if (result.esExito) {
                                    ref.invalidate(mealExtrasProvider(start));
                                  }
                                  return result;
                                },
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      if (value.message != null) Text(value.message!),
                      Text(
                        'Cambiar receta del plan vigente',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      Text(
                        (plan?.week.isNotEmpty ?? false)
                            ? 'El cambio se guarda en la plantilla para este día de la semana.'
                            : 'El cambio se aplica a la plantilla que usas cada día.',
                      ),
                      ref
                          .watch(recipeRecommendationsProvider(meal.type))
                          .when(
                            loading: () => const LinearProgressIndicator(),
                            error: (_, _) => const Text(
                              'No se pudieron cargar las alternativas.',
                            ),
                            data: (recipes) => _Substitutes(
                              recipes: recipes
                                  .where((r) => r.id != meal.recipe.id)
                                  .toList(),
                              onSelect: value.busy
                                  ? null
                                  : (recipe) async {
                                      if (!await _confirm(
                                        context,
                                        title: '¿Cambiar a ${recipe.name}?',
                                        body:
                                            'Reemplazará a ${meal.recipe.name} en tu plan.',
                                        action: 'Cambiar',
                                      )) {
                                        return;
                                      }
                                      await ref
                                          .read(
                                            nutritionControllerProvider
                                                .notifier,
                                          )
                                          .substitute(
                                            value.plan!.id,
                                            meal,
                                            recipe,
                                            selectedDate,
                                          );
                                    },
                            ),
                          ),
                    ],
                  );
                },
              ),
        ),
      ),
    );
  }
}

/// Muestra las alternativas por partes: el servidor puede devolver cientos y
/// construirlas todas a la vez congela la pantalla. Las recetas con
/// suplemento, opcionales, van en su propio grupo para que no queden al final.
Future<bool> _confirm(
  BuildContext context, {
  required String title,
  required String body,
  required String action,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(action),
          ),
        ],
      ),
    ) ==
    true;

class _Substitutes extends StatefulWidget {
  const _Substitutes({required this.recipes, required this.onSelect});
  final List<Recipe> recipes;
  final void Function(Recipe)? onSelect;
  @override
  State<_Substitutes> createState() => _SubstitutesState();
}

class _SubstitutesState extends State<_Substitutes> {
  static const _page = 12;
  int _regular = _page, _supplement = _page;

  Widget _card(Recipe recipe) => RecipePhotoCard(
    recipe: recipe,
    detail: '${recipe.kcalForPortion(1).round()} kcal por porción base',
    caption: 'Sustituir por esta receta · Foto ilustrativa',
    onTap: widget.onSelect == null ? null : () => widget.onSelect!(recipe),
  );

  List<Widget> _group(List<Recipe> items, int shown, VoidCallback more) => [
    for (final recipe in items.take(shown)) _card(recipe),
    if (items.length > shown)
      TextButton(
        onPressed: more,
        child: Text('Ver más (${items.length - shown})'),
      ),
  ];

  @override
  Widget build(BuildContext context) {
    final supplement = [
      for (final r in widget.recipes)
        if (r.tags.contains('requiere_suplemento')) r,
    ];
    final regular = [
      for (final r in widget.recipes)
        if (!r.tags.contains('requiere_suplemento')) r,
    ];
    if (widget.recipes.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 12),
        child: Text(
          'No hay otras recetas compatibles con tus preferencias y tu despensa. '
          'Agrega alimentos en "Mis alimentos disponibles" para ver más opciones.',
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ..._group(regular, _regular, () => setState(() => _regular += _page)),
        if (supplement.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(
            'Con proteína en polvo (opcional)',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          ..._group(
            supplement,
            _supplement,
            () => setState(() => _supplement += _page),
          ),
        ],
      ],
    );
  }
}

class _ExtrasLoadError extends StatelessWidget {
  const _ExtrasLoadError({required this.onRetry});
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => NutritionPanel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Mostramos la receta base. No pudimos cargar tus ingredientes extra.',
        ),
        TextButton(onPressed: onRetry, child: const Text('Reintentar extras')),
      ],
    ),
  );
}

String _mealName(String type) => switch (type) {
  'desayuno' => 'Desayuno',
  'almuerzo' => 'Almuerzo',
  'cena' => 'Cena',
  'snack' => 'Entre comidas',
  _ => type,
};
