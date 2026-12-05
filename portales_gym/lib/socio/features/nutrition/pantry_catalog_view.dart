import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/pantry.dart';
import '../../../design_system/design_system.dart';
import 'pantry_food_photos.dart';
import 'pantry_illustration_catalog.dart';
import 'pantry_photo_catalog.dart';

enum PantryCategory {
  proteins('Proteínas', Icons.egg_outlined, [
    'carnes',
    'huevos',
    'leches',
    'pescados',
    'leguminosas',
    'legumbres',
    'proteinas',
  ]),
  carbs('Carbohidratos', Icons.rice_bowl_outlined, [
    'cereales',
    'tuberculos',
    'productos azucarados',
    'carbohidratos',
  ]),
  fats('Grasas', Icons.water_drop_outlined, ['grasas', 'aceites']),
  fruit('Frutas', Icons.apple_outlined, ['frutas']),
  vegetables('Verduras', Icons.eco_outlined, ['verduras', 'hortalizas']);

  const PantryCategory(this.label, this.icon, this.prefixes);
  final String label;
  final IconData icon;
  final List<String> prefixes;

  bool matches(String group) {
    final normalized = pantrySearchText(group);
    return prefixes.any(normalized.startsWith);
  }

  static String groupLabel(String group) {
    final names = const {
      'carnes': 'Carnes',
      'pescados': 'Pescados y mariscos',
      'huevos': 'Huevos',
      'leches': 'Lácteos',
      'leguminosas': 'Legumbres',
      'cereales': 'Cereales',
      'tuberculos': 'Tubérculos y raíces',
      'productos azucarados': 'Productos azucarados',
      'alimentos infantiles': 'Alimentos infantiles',
      'bebidas': 'Bebidas',
      'miscelaneos': 'Misceláneos',
    };
    final normalized = pantrySearchText(group);
    for (final entry in names.entries) {
      if (normalized.startsWith(entry.key)) return entry.value;
    }
    return values.where((c) => c.matches(group)).firstOrNull?.label ?? group;
  }
}

class PantryCatalogView extends StatelessWidget {
  const PantryCatalogView({
    super.key,
    required this.search,
    required this.query,
    required this.category,
    required this.group,
    required this.result,
    required this.selectedIds,
    required this.selectedOnly,
    required this.enabled,
    required this.options,
    required this.error,
    required this.onToggleFood,
    required this.onSearch,
    required this.onCategory,
    required this.onGroup,
    required this.onShowMarked,
    required this.onRetry,
  });

  final TextEditingController search;
  final String query, group;
  final PantryCategory? category;
  final AsyncValue<PantrySearchResult> result;
  final Set<String> selectedIds;
  final bool selectedOnly, enabled;
  final Widget options;
  final String? error;
  final void Function(String, bool) onToggleFood;
  final ValueChanged<String> onSearch, onGroup;
  final ValueChanged<PantryCategory?> onCategory;
  final VoidCallback onShowMarked, onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final data = result.value;
    final filtered =
        selectedOnly ||
        query.trim().isNotEmpty ||
        category != null ||
        group.isNotEmpty;
    final foods = _visibleFoods(data, filtered: filtered);
    final resultCount = foods.length == 1
        ? '1 resultado'
        : '${foods.length} resultados';

    return SafeArea(
      top: false,
      bottom: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 712),
          child: CustomScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Marca los alimentos que tienes para actualizar tu plan.',
                        style: theme.textTheme.bodySmall,
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: search,
                        enabled: enabled,
                        textInputAction: TextInputAction.search,
                        onChanged: onSearch,
                        onSubmitted: (_) => FocusScope.of(context).unfocus(),
                        decoration: InputDecoration(
                          hintText: 'Buscar alimentos…',
                          prefixIcon: const Icon(Icons.search_rounded),
                          suffixIcon: query.isEmpty
                              ? null
                              : IconButton(
                                  tooltip: 'Limpiar búsqueda',
                                  onPressed: enabled
                                      ? () {
                                          search.clear();
                                          onSearch('');
                                        }
                                      : null,
                                  icon: const Icon(Icons.close),
                                ),
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            vertical: 13,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            _chip(
                              context,
                              'Todos',
                              Icons.grid_view_rounded,
                              null,
                            ),
                            for (final category in PantryCategory.values) ...[
                              const SizedBox(width: 7),
                              _chip(
                                context,
                                category.label,
                                category.icon,
                                category,
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      _MarkedCard(
                        count: selectedIds.length,
                        active: selectedOnly,
                        onTap: enabled
                            ? () {
                                FocusScope.of(context).unfocus();
                                onShowMarked();
                              }
                            : null,
                      ),
                      if (error != null) ...[
                        const SizedBox(height: 10),
                        CajaError(mensaje: error),
                      ],
                      const SizedBox(height: 6),
                      ExpansionTile(
                        tilePadding: EdgeInsets.zero,
                        shape: const Border(),
                        collapsedShape: const Border(),
                        dense: true,
                        visualDensity: VisualDensity.compact,
                        title: Text(
                          'Opciones del plan',
                          style: theme.textTheme.bodySmall,
                        ),
                        children: [options, const PantryPhotoCredits()],
                      ),
                      if (data != null)
                        Row(
                          children: [
                            Expanded(
                              child: Wrap(
                                alignment: WrapAlignment.spaceBetween,
                                spacing: 10,
                                runSpacing: 4,
                                children: [
                                  Text(
                                    '${data.total} alimentos disponibles',
                                    style: theme.textTheme.bodySmall,
                                  ),
                                  Semantics(
                                    liveRegion: true,
                                    child: Text(
                                      selectedIds.length == 1
                                          ? '1 seleccionado'
                                          : '${selectedIds.length} seleccionados',
                                      style: theme.textTheme.labelSmall
                                          ?.copyWith(color: colors.primary),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            PopupMenuButton<String>(
                              tooltip: 'Todos los grupos del catálogo',
                              icon: Icon(
                                Icons.tune_rounded,
                                color: group.isEmpty
                                    ? colors.onSurfaceVariant
                                    : colors.primary,
                              ),
                              enabled: enabled && data.groups.isNotEmpty,
                              onSelected: onGroup,
                              itemBuilder: (_) => [
                                const PopupMenuItem(
                                  value: '',
                                  child: Text('Todos los grupos'),
                                ),
                                for (final g in data.groups)
                                  PopupMenuItem(
                                    value: g,
                                    child: Text(PantryCategory.groupLabel(g)),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      if (filtered && data != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Text(
                            group.isEmpty
                                ? resultCount
                                : '${PantryCategory.groupLabel(group)} · $resultCount',
                            style: theme.textTheme.bodySmall,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                sliver: foods.isEmpty
                    ? SliverToBoxAdapter(child: _empty(context, data))
                    : SliverList.builder(
                        itemCount: foods.length,
                        itemBuilder: (context, index) {
                          final food = foods[index];
                          return Padding(
                            key: ValueKey(food.id),
                            padding: const EdgeInsets.only(bottom: 8),
                            child: _FoodCard(
                              food: food,
                              selected: selectedIds.contains(food.id),
                              onChanged: enabled
                                  ? (checked) =>
                                        onToggleFood(food.id, checked == true)
                                  : null,
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<PantryFood> _visibleFoods(
    PantrySearchResult? data, {
    required bool filtered,
  }) {
    if (data == null) return const [];
    final category = this.category;
    if (category != null) {
      return data.foods.where((food) => category.matches(food.group)).toList();
    }
    if (filtered) return data.foods;

    // Las miniaturas verificadas aparecen primero en el catálogo sin filtros.
    final photographed = <String, PantryFood>{};
    final others = <PantryFood>[];
    for (final food in data.foods) {
      if (pantryPhotoCatalog.containsKey(food.id)) {
        photographed[food.id] = food;
      } else {
        others.add(food);
      }
    }
    return [
      for (final id in pantryPhotoCatalog.keys) ?photographed[id],
      ...others,
    ];
  }

  Widget _chip(
    BuildContext context,
    String label,
    IconData icon,
    PantryCategory? value,
  ) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final active = category == value && group.isEmpty;
    return ChoiceChip(
      label: Text(label),
      avatar: Icon(
        icon,
        size: 18,
        color: active ? colors.onPrimary : colors.onSurface,
      ),
      selected: active,
      showCheckmark: false,
      selectedColor: colors.primary,
      backgroundColor: colors.surface,
      side: BorderSide(color: active ? colors.primary : colors.outlineVariant),
      shape: const StadiumBorder(),
      labelStyle: theme.textTheme.labelSmall?.copyWith(
        color: active ? colors.onPrimary : colors.onSurface,
      ),
      onSelected: enabled ? (_) => onCategory(value) : null,
    );
  }

  Widget _empty(BuildContext context, PantrySearchResult? data) {
    if (result.isLoading) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: CircularProgressIndicator(),
        ),
      );
    }
    if (result.hasError || data?.total == 0) {
      return MobileEmptyState(
        icon: Icons.cloud_off_outlined,
        title: 'No pudimos cargar los alimentos',
        detail: 'Revisa tu conexión e inténtalo de nuevo.',
        action: TextButton(
          onPressed: onRetry,
          child: const Text('Reintentar alimentos'),
        ),
      );
    }
    return MobileEmptyState(
      icon: selectedOnly
          ? Icons.shopping_basket_outlined
          : Icons.search_off_rounded,
      title: selectedOnly && selectedIds.isEmpty
          ? 'Aún no marcaste alimentos'
          : 'No encontramos coincidencias',
      detail: selectedOnly && selectedIds.isEmpty
          ? 'Marca alimentos en el catálogo para verlos aquí.'
          : 'Prueba otro nombre o grupo.',
    );
  }
}

class _MarkedCard extends StatelessWidget {
  const _MarkedCard({required this.count, required this.active, this.onTap});
  final int count;
  final bool active;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Material(
      color: Color.alphaBlend(
        colors.primary.withValues(alpha: .07),
        colors.surface,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: colors.primary.withValues(alpha: active ? .85 : .5),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        dense: true,
        leading: Icon(
          Icons.shopping_cart_outlined,
          color: colors.primary,
          size: 26,
        ),
        title: Text(
          active ? 'Ver todos los alimentos' : 'Ver marcados ($count)',
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        subtitle: Text(
          active
              ? 'Mostrando los alimentos seleccionados'
              : 'Revisa tu selección',
          style: theme.textTheme.bodySmall,
        ),
        trailing: Icon(
          active ? Icons.close_rounded : Icons.chevron_right_rounded,
        ),
        enabled: onTap != null,
        onTap: onTap,
      ),
    );
  }
}

class _FoodCard extends StatelessWidget {
  const _FoodCard({required this.food, required this.selected, this.onChanged});
  final PantryFood food;
  final bool selected;
  final ValueChanged<bool?>? onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final radius = BorderRadius.circular(15);
    final category = PantryCategory.groupLabel(food.group);
    final subtitle = pantryIllustrationIds.contains(food.id)
        ? '$category · Ilustración IA'
        : category;
    return Material(
      color: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(
          color: selected
              ? colors.primary.withValues(alpha: .45)
              : colors.outlineVariant,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: MergeSemantics(
        child: CheckboxListTile(
          contentPadding: const EdgeInsetsDirectional.fromSTEB(8, 6, 6, 6),
          visualDensity: VisualDensity.standard,
          secondary: PantryFoodPhoto(foodId: food.id),
          title: Text(food.name, style: theme.textTheme.titleSmall),
          subtitle: Text(subtitle, style: theme.textTheme.bodySmall),
          value: selected,
          onChanged: onChanged,
          checkboxShape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(4),
          ),
        ),
      ),
    );
  }
}
