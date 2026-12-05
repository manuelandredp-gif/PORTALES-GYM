import 'recipe_photo.dart';
import 'meal_completion.dart';
import 'shopping_list.dart';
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
import 'dart:math' as math;

import 'package:intl/intl.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/models/nutrition.dart';
import '../../../data/feature_providers.dart';
import 'nutrition_controller.dart';
import 'nutrition_plan_review_panel.dart';
import '../../../design_system/design_system.dart';
import '../../member_shell.dart' show QuickActionsButton;
import '../../widgets/member_reference_layout.dart';

part 'nutrition_dashboard.dart';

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
              final meals = plan?.meals ?? const <PlannedMeal>[];
              final visibleMeals = day?['slot'] == 'tarde'
                  ? [
                      ...meals.where((meal) => meal.type != 'snack'),
                      ...meals.where((meal) => meal.type == 'snack'),
                    ]
                  : meals;
              final style = MemberReference(context);
              final date = nutritionDateKey(selectedDate);
              final completed = plan == null
                  ? null
                  : ref.watch(completedMealsProvider(date)).value;
              final logged = plan?.meals.where(
                (meal) => completed?.contains(mealCompletionKey(meal)) ?? false,
              );
              final completedKcal = logged?.fold<double>(
                0,
                (sum, meal) => sum + meal.kcal,
              );
              return style.viewport(
                child: CustomScrollView(
                  controller: _scroll,
                  slivers: [
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(
                        style.unit(13.5),
                        style.unit(5),
                        style.unit(13.5),
                        style.unit(16),
                      ),
                      sliver: SliverFillRemaining(
                        hasScrollBody: false,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _NutritionHeader(
                              onCalendar: () async {
                                final monday = nutritionWeekStart(today);
                                final date = await showDatePicker(
                                  context: context,
                                  initialDate: selectedDate,
                                  firstDate: monday,
                                  lastDate: monday.add(const Duration(days: 6)),
                                  currentDate: today,
                                );
                                if (date != null && mounted) _selectDate(date);
                              },
                            ),
                            style.gap(11),
                            _PlanWeek(
                              selected: selectedDate,
                              week: state.plan?.week ?? [],
                              onChanged: _selectDate,
                            ),
                            if (plan != null) ...[
                              style.gap(9),
                              _NutritionTargets(
                                plan: plan,
                                onDetails: () => showModalBottomSheet<void>(
                                  context: context,
                                  isScrollControlled: true,
                                  useSafeArea: true,
                                  builder: (context) => SafeArea(
                                    child: SingleChildScrollView(
                                      padding: const EdgeInsets.all(12),
                                      child: NutritionPlanReviewPanel(
                                        plan: plan,
                                        initiallyExpanded: true,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                            style.gap(11),
                            _MealHeading(
                              title: isToday
                                  ? 'Qué comer hoy'
                                  : 'Qué comer el ${_shortDate(selectedDate)}',
                              summary: plan == null
                                  ? null
                                  : '${_numberLabel.format(completedKcal ?? 0)} kcal · ${logged?.length ?? 0}/${plan.meals.length} comidas',
                            ),
                            if (!isToday)
                              Align(
                                alignment: AlignmentDirectional.centerStart,
                                child: TextButton(
                                  onPressed: () => _selectDate(today),
                                  child: const Text('Volver a hoy'),
                                ),
                              ),
                            style.gap(6),
                            if (state.message != null) Text(state.message!),
                            if (plan == null)
                              const MobileEmptyState(
                                icon: Icons.restaurant_menu,
                                title: 'Comer bien, a tu medida',
                                detail: 'Prepara tu plan con recetas compatibles con tus preferencias y alergias.',
                              ),
                            if (plan != null) ...[
                              for (final (index, meal)
                                  in visibleMeals.indexed) ...[
                                if (index != 0) style.gap(5.5),
                                _MealRow(
                                  meal: meal,
                                  date: date,
                                  isComplete:
                                      completed?.contains(
                                        mealCompletionKey(meal),
                                      ) ??
                                      false,
                                  label:
                                      day?['training'] == true &&
                                          meal.type == 'snack' &&
                                          day?['slot'] != null
                                      ? 'Recuperación · ${day!['slot']}'
                                      : _mealName(meal.type),
                                  onTap: () => context.push(
                                    '/nutricion/comida/${meal.id}?date=$date',
                                  ),
                                ),
                              ],
                              if (additions?.isLoading == true)
                                const LinearProgressIndicator(
                                  semanticsLabel:
                                      'Consultando ingredientes extra',
                                ),
                              if (additions?.hasError == true)
                                _ExtrasLoadError(
                                  onRetry: () =>
                                      ref.invalidate(mealExtrasProvider(start)),
                                ),
                            ],
                            style.gap(15),
                            _NutritionActions(
                              label: state.busy
                                  ? 'Preparando…'
                                  : plan == null
                                  ? 'Preparar mi plan'
                                  : 'Actualizar mi plan',
                              onUpdate: state.busy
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
                                      if (!context.mounted) return;
                                      await ref
                                          .read(
                                            nutritionControllerProvider
                                                .notifier,
                                          )
                                          .generate();
                                    },
                              onRecipes: () => context.push('/recetas'),
                            ),
                          ],
                        ),
                      ),
                    ),
                    SliverPadding(
                      padding: EdgeInsets.symmetric(
                        horizontal: style.unit(13.5),
                      ),
                      sliver: SliverList.list(
                        children: [
                          if (plan != null) ShoppingList(plan: plan),
                          TextButton.icon(
                            onPressed: () => context.push('/despensa'),
                            icon: const Icon(Icons.kitchen_outlined),
                            label: const Text('Mis alimentos disponibles'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
    ),
  );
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
