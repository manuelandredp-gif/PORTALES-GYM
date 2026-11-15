import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/result.dart';
import '../../../core/models/meal_extra.dart';
import '../../../core/models/nutrition.dart';
import '../../../core/models/pantry.dart';
import '../../../design_system/design_system.dart';
import 'nutrition_extras.dart';

class MealExtrasEditor extends ConsumerStatefulWidget {
  const MealExtrasEditor({
    super.key,
    required this.meal,
    this.otherMealsKcal,
    this.targetKcal,
    this.onSave,
    this.onReload,
  });
  final PlannedMeal meal;
  final double? otherMealsKcal, targetKcal;
  final Future<Result<void>> Function(List<MealExtra>)? onSave;
  final VoidCallback? onReload;
  @override
  ConsumerState<MealExtrasEditor> createState() => _MealExtrasEditorState();
}

class _MealExtrasEditorState extends ConsumerState<MealExtrasEditor> {
  late List<MealExtra> _extras;
  bool _saving = false;
  String? _error;
  @override
  void initState() {
    super.initState();
    _extras = [...widget.meal.extras];
  }

  Future<void> _quantity(ExtraFood food) async {
    final previous = _extras.where((e) => e.food.id == food.id).firstOrNull;
    final result = await showDialog<MealExtra>(
      context: context,
      builder: (_) => _ExtraQuantity(food: food, previous: previous),
    );
    if (!mounted || result == null) return;
    setState(() {
      _extras = [..._extras.where((e) => e.food.id != food.id), result];
      _error = null;
    });
  }

  Future<void> _add(List<ExtraFood> foods) async {
    final food = await showModalBottomSheet<ExtraFood>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _ExtraFoodPicker(foods: foods),
    );
    if (mounted && food != null) await _quantity(food);
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final result = await widget.onSave!(List.unmodifiable(_extras));
    if (!mounted) return;
    setState(() {
      _saving = false;
      _error = result.falloOnull?.mensaje;
    });
    if (result.esExito) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Añadidos guardados para esta comida.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final adjusted = PlannedMeal(
      id: widget.meal.id,
      type: widget.meal.type,
      recipe: widget.meal.recipe,
      multiplier: widget.meal.multiplier,
      extras: _extras,
    );
    final daily = widget.otherMealsKcal == null
        ? null
        : widget.otherMealsKcal! + adjusted.kcal;
    final foods = ref.watch(extraFoodsProvider);
    return MobileFeaturePanel(
      calm: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Personaliza tu plato',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          const Text(
            'Añade lo que realmente vas a usar. Indica los gramos y respeta el estado de pesado de cada alimento.',
          ),
          const SizedBox(height: 12),
          for (final extra in _extras)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(extra.food.name),
              subtitle: Text(
                '${extra.grams.toStringAsFixed(2)} g · ${extra.kcal.toStringAsFixed(2)} kcal\n${extra.food.state}',
              ),
              trailing: Wrap(
                children: [
                  IconButton(
                    tooltip: 'Editar gramos de ${extra.food.name}',
                    onPressed: _saving ? null : () => _quantity(extra.food),
                    icon: const Icon(Icons.edit_outlined),
                  ),
                  IconButton(
                    tooltip: 'Quitar ${extra.food.name}',
                    onPressed: _saving
                        ? null
                        : () => setState(() {
                            _extras.remove(extra);
                            _error = null;
                          }),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
          foods.when(
            loading: () => const LinearProgressIndicator(),
            error: (_, _) => TextButton(
              onPressed: () => ref.invalidate(extraFoodsProvider),
              child: const Text(
                'Reintentar ingredientes con información revisada',
              ),
            ),
            data: (options) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                OutlinedButton.icon(
                  onPressed: _saving || _extras.length >= 20 || options.isEmpty
                      ? null
                      : () => _add(options),
                  icon: const Icon(Icons.add),
                  label: const Text('Añadir ingrediente'),
                ),
                if (options.isEmpty)
                  const Text(
                    'No hay ingredientes revisados compatibles con tus preferencias.',
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Tu porción: ${adjusted.kcal.toStringAsFixed(2)} kcal',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          Text(
            'P ${adjusted.protein.toStringAsFixed(2)} g · C ${adjusted.carbs.toStringAsFixed(2)} g · G ${adjusted.fat.toStringAsFixed(2)} g',
          ),
          if (_extras.isNotEmpty)
            Text(
              'Los añadidos aportan ${adjusted.extraKcal.toStringAsFixed(2)} kcal.',
            ),
          if (daily != null && widget.targetKcal != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'Con este ajuste, tu día suma ${daily.toStringAsFixed(2)} kcal. Objetivo: ${widget.targetKcal!.toStringAsFixed(0)} kcal.',
                style: TextStyle(
                  color:
                      (daily - widget.targetKcal!).abs() >
                          widget.targetKcal! * .05
                      ? Theme.of(context).colorScheme.primary
                      : null,
                ),
              ),
            ),
          const SizedBox(height: 8),
          const Text(
            'La foto y las instrucciones corresponden a la receta base.',
          ),
          if (_error != null) CajaError(mensaje: _error),
          if (_error != null && widget.onReload != null)
            TextButton(
              onPressed: widget.onReload,
              child: const Text('Actualizar comida'),
            ),
          if (widget.onSave != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: FilledButton.icon(
                onPressed: _saving ? null : _save,
                icon: Icon(_saving ? Icons.hourglass_top : Icons.save_outlined),
                label: Text(
                  _saving ? 'Guardando…' : 'Guardar añadidos de esta comida',
                ),
              ),
            )
          else
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                'Este es un cálculo de prueba. Para guardarlo, abre una comida de tu plan.',
              ),
            ),
        ],
      ),
    );
  }
}

class _ExtraFoodPicker extends StatefulWidget {
  const _ExtraFoodPicker({required this.foods});
  final List<ExtraFood> foods;
  @override
  State<_ExtraFoodPicker> createState() => _ExtraFoodPickerState();
}

class _ExtraFoodPickerState extends State<_ExtraFoodPicker> {
  late List<({ExtraFood food, String name})> _entries;
  late List<ExtraFood> _foods;
  String _query = '';
  @override
  void initState() {
    super.initState();
    _indexFoods();
  }

  @override
  void didUpdateWidget(covariant _ExtraFoodPicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.foods, widget.foods)) _indexFoods();
  }

  void _indexFoods() {
    _entries = [
      for (final food in widget.foods)
        (food: food, name: pantrySearchText(food.name)),
    ];
    _filterFoods(_query);
  }

  void _filterFoods(String value) {
    _query = pantrySearchText(value);
    _foods = [
      for (final row in _entries)
        if (row.name.contains(_query)) row.food,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.viewInsetsOf(context).bottom;
    final available = MediaQuery.sizeOf(context).height - inset;
    return Padding(
      padding: EdgeInsets.only(bottom: inset),
      child: SizedBox(
        height: available * .9,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (available > 400)
                Text(
                  'Añadir a mi plato',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              if (inset == 0)
                const Text(
                  'Alimentos con información nutricional revisada y compatibles con tus preferencias.',
                ),
              const SizedBox(height: 12),
              TextField(
                decoration: const InputDecoration(
                  labelText: 'Buscar ingrediente',
                  prefixIcon: Icon(Icons.search),
                ),
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => FocusScope.of(context).unfocus(),
                onChanged: (value) => setState(() => _filterFoods(value)),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: ListView.builder(
                  itemCount: _foods.length,
                  itemBuilder: (context, index) {
                    final food = _foods[index];
                    return ListTile(
                      title: Text(food.name),
                      subtitle: Text(
                        '${food.state}\n${food.kcal.toStringAsFixed(2)} kcal / 100 g',
                      ),
                      trailing: const Icon(Icons.add_circle_outline),
                      onTap: () => Navigator.of(context).pop(food),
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
}

class _ExtraQuantity extends StatefulWidget {
  const _ExtraQuantity({required this.food, this.previous});
  final ExtraFood food;
  final MealExtra? previous;
  @override
  State<_ExtraQuantity> createState() => _ExtraQuantityState();
}

class _ExtraQuantityState extends State<_ExtraQuantity> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _grams;
  @override
  void initState() {
    super.initState();
    _grams = TextEditingController(
      text: widget.previous?.grams.toStringAsFixed(2) ?? '',
    );
  }

  @override
  void dispose() {
    _grams.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: Text(widget.food.name),
    content: SingleChildScrollView(
      child: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.food.state),
            const Text(
              'Estos gramos se sumarán a los ingredientes de la receta base.',
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _grams,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: widget.previous == null
                    ? 'Cantidad que añadirás'
                    : 'Cantidad extra total',
                suffixText: 'g',
                hintText: 'Ej. 25,50',
              ),
              validator: (value) => parseExtraGrams(value ?? '') == null
                  ? 'Usa de 0,01 a 2.000 g, con hasta dos decimales.'
                  : null,
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Cancelar'),
      ),
      FilledButton(
        onPressed: () {
          if (_form.currentState!.validate()) {
            Navigator.of(context).pop(
              MealExtra(
                food: widget.food,
                gramHundredths: parseExtraGrams(_grams.text)!,
              ),
            );
          }
        },
        child: const Text('Añadir'),
      ),
    ],
  );
}
