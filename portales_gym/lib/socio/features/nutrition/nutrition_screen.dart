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

import '../../widgets/member_tabs.dart';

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
  DateTime get _date =>
      _selectedDate ??
      gymToday(
        ref.read(clockProvider),
        timezone:
            ref.read(memberContextProvider).value?.gymTimezone ??
            'America/Lima',
      );
  Future<void> _chooseDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (date != null && mounted) setState(() => _selectedDate = date);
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
              final selectedDate = _date;
              final start = nutritionDateKey(nutritionWeekStart(selectedDate));
              final additions = state.plan == null
                  ? null
                  : ref.watch(mealExtrasProvider(start));
              if (additions?.isLoading == true) {
                return const Center(child: CircularProgressIndicator());
              }
              if (additions?.hasError == true) {
                return _ExtrasLoadError(
                  onRetry: () => ref.invalidate(mealExtrasProvider(start)),
                );
              }
              final plan = state.plan == null
                  ? null
                  : personalPlanForDate(
                      state.plan!,
                      selectedDate,
                      additions?.value ?? [],
                    );
              final day = state.plan?.day(selectedDate.weekday);
              return NutritionPage(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Alimentación',
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                      ),
                      IconButton(
                        onPressed: () => context.push('/despensa'),
                        tooltip: 'Mis alimentos disponibles',
                        icon: const Icon(Icons.kitchen_outlined),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  MemberTabs(
                    labels: const ['Plan de comidas', 'Recetas'],
                    selected: 0,
                    onSelected: (i) {
                      if (i == 1) context.push('/recetas');
                    },
                  ),
                  const SizedBox(height: 14),
                  _DateButton(date: selectedDate, onTap: _chooseDate),
                  const SizedBox(height: 12),
                  _PlanWeek(
                    selected: selectedDate,
                    week: state.plan?.week ?? [],
                    onChanged: (date) => setState(() => _selectedDate = date),
                  ),
                  const SizedBox(height: 12),
                  if (day != null)
                    Text(
                      day['training'] == true
                          ? 'Entrenamiento · ${day['slot']}'
                          : 'Descanso · menos carbohidratos',
                    ),
                  if (state.message != null) Text(state.message!),
                  if (plan == null)
                    const MobileEmptyState(
                      icon: Icons.restaurant_menu,
                      title: 'Comer bien, a tu medida',
                      detail: 'Prepara tu plan con recetas compatibles con tus preferencias y alergias.',
                    ),
                  if (plan != null) ...[
                    NutritionTotals(plan: plan),
                    NutritionPlanReviewPanel(plan: plan),
                    const SizedBox(height: 20),
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 18,
                      children: [
                        Text(
                          'Tus comidas',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        TextButton(
                          onPressed: () => context.push('/recetas'),
                          child: const Text('Ver todas →'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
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
                    ShoppingList(plan: plan),
                  ],
                  const SizedBox(height: 16),
                  if (plan != null)
                    ExpansionTile(
                      title: const Text('Objetivos diarios estimados'),
                      children: [
                        Text(
                          '${plan.targetKcal.toStringAsFixed(0)} kcal · P ${plan.targetProtein.toStringAsFixed(0)} g · C ${plan.targetCarbs.toStringAsFixed(0)} g · G ${plan.targetFat.toStringAsFixed(0)} g',
                        ),
                      ],
                    ),
                  FilledButton.icon(
                    onPressed: state.busy
                        ? null
                        : () => unawaited(
                            ref
                                .read(nutritionControllerProvider.notifier)
                                .generate(),
                          ),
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
                  OutlinedButton(
                    onPressed: () => context.push('/recetas'),
                    child: const Text('Explorar recetas y preparación'),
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

/// Botón con el día elegido; abre el calendario.
class _DateButton extends StatelessWidget {
  const _DateButton({required this.date, required this.onTap});
  final DateTime date;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const months = [
      'Ene',
      'Feb',
      'Mar',
      'Abr',
      'May',
      'Jun',
      'Jul',
      'Ago',
      'Sep',
      'Oct',
      'Nov',
      'Dic',
    ];
    return Semantics(
      button: true,
      label: 'Elegir día del plan',
      child: Material(
        color: theme.colorScheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: theme.colorScheme.outlineVariant),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                children: [
                  Icon(
                    Icons.calendar_month_outlined,
                    size: 20,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Plan del ${date.day} de ${months[date.month - 1]}',
                      style: theme.textTheme.bodyMedium,
                    ),
                  ),
                  const Icon(Icons.chevron_right),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Comida del plan en fila compacta: foto, tipo, nombre, kcal y minutos.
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

class NutritionTotals extends StatelessWidget {
  const NutritionTotals({super.key, required this.plan});
  final NutritionPlan plan;
  @override
  Widget build(BuildContext context) =>
      NutritionPanel(child: _NutritionNumbers(plan: plan));
}

class _NutritionNumbers extends StatelessWidget {
  const _NutritionNumbers({required this.plan});
  final NutritionPlan plan;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        'Resumen nutricional',
        style: Theme.of(context).textTheme.titleMedium,
      ),
      const SizedBox(height: 12),
      if (plan.meals.any((meal) => meal.extras.isNotEmpty))
        const Text(
          'Incluye tus ingredientes extra guardados. El objetivo diario no cambia.',
        ),
      LayoutBuilder(
        builder: (context, constraints) {
          final ring = _PlanEnergy(plan: plan);
          final bars = Column(
            children: [
              _MacroBar(
                label: 'Proteína',
                value: plan.actualProtein,
                target: plan.targetProtein,
              ),
              _MacroBar(
                label: 'Carbohidratos',
                value: plan.actualCarbs,
                target: plan.targetCarbs,
              ),
              _MacroBar(
                label: 'Grasas',
                value: plan.actualFat,
                target: plan.targetFat,
              ),
            ],
          );
          if (constraints.maxWidth < 240 ||
              MediaQuery.textScalerOf(context).scale(16) > 24) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(child: ring),
                const SizedBox(height: 24),
                bars,
              ],
            );
          }
          return Row(
            children: [
              ring,
              const SizedBox(width: 20),
              Expanded(child: bars),
            ],
          );
        },
      ),
      const SizedBox(height: 16),
      Text(
        'Valores del plan; no es consumo registrado.',
        style: Theme.of(context).textTheme.bodySmall,
      ),
    ],
  );
}

class _PlanEnergy extends StatelessWidget {
  const _PlanEnergy({required this.plan});
  final NutritionPlan plan;
  @override
  Widget build(BuildContext context) {
    if (MediaQuery.textScalerOf(context).scale(16) > 24) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            plan.actualKcal.toStringAsFixed(0),
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 8),
          Text('kcal del plan', style: Theme.of(context).textTheme.bodyMedium),
        ],
      );
    }
    return SizedBox.square(
      dimension: 116,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: CircularProgressIndicator(
              value: plan.targetKcal > 0
                  ? (plan.actualKcal / plan.targetKcal).clamp(0, 1)
                  : 0,
              strokeWidth: 8,
              backgroundColor: Theme.of(context).colorScheme.outlineVariant,
              strokeCap: StrokeCap.round,
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  plan.actualKcal.toStringAsFixed(0),
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                Text(
                  'kcal del plan',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MacroBar extends StatelessWidget {
  const _MacroBar({
    required this.label,
    required this.value,
    required this.target,
  });
  final String label;
  final double value, target;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          children: [
            Text(label, style: Theme.of(context).textTheme.bodySmall),
            Text(
              '${value.toStringAsFixed(0)} g',
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ],
        ),
        const SizedBox(height: 6),
        LinearProgressIndicator(
          minHeight: 6,
          borderRadius: BorderRadius.circular(3),
          color: label == 'Proteína'
              ? const Color(0xFF16C784)
              : label == 'Grasas'
              ? const Color(0xFFFF9F43)
              : Theme.of(context).colorScheme.primary,
          value: target > 0 ? (value / target).clamp(0, 1) : 0,
          backgroundColor: Theme.of(context).colorScheme.outlineVariant,
        ),
      ],
    ),
  );
}

class MealDetailScreen extends ConsumerWidget {
  const MealDetailScreen({super.key, required this.mealId, this.date});
  final String mealId;
  final DateTime? date;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedDate =
        date ??
        gymToday(
          ref.read(clockProvider),
          timezone:
              ref.read(memberContextProvider).value?.gymTimezone ??
              'America/Lima',
        );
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
                  if (additions.isLoading) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (additions.hasError) {
                    return _ExtrasLoadError(
                      onRetry: () => ref.invalidate(mealExtrasProvider(start)),
                    );
                  }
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
                        'Sustituir por una receta compatible',
                        style: Theme.of(context).textTheme.titleLarge,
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
                                  : (recipe) => unawaited(
                                      ref
                                          .read(
                                            nutritionControllerProvider
                                                .notifier,
                                          )
                                          .substitute(mealId, recipe.id),
                                    ),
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
  Widget build(BuildContext context) => NutritionPage(
    children: [
      const MobileHeading(
        title: 'Tus ingredientes extra',
        description: 'No pudimos comprobar los añadidos de esta semana.',
      ),
      FilledButton(onPressed: onRetry, child: const Text('Reintentar')),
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
