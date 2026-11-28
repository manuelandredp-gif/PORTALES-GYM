import 'recipe_choice_tags.dart';
import 'recipe_ingredient_picker.dart';
import '../../../core/domain/services/nutrition_calculator.dart';
import '../../../data/feature_providers.dart';
import '../../../data/providers.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'recipe_editor_controller.dart';
import 'nutrition_admin_controller.dart';

class RecipeEditorDialog extends ConsumerStatefulWidget {
  const RecipeEditorDialog({super.key, this.recipeId = ''});
  final String recipeId;
  @override
  ConsumerState<RecipeEditorDialog> createState() => _RecipeEditorDialogState();
}

class _RecipeEditorDialogState extends ConsumerState<RecipeEditorDialog> {
  final _name = TextEditingController(),
      _minutes = TextEditingController(text: '20'),
      _servings = TextEditingController(text: '1'),
      _image = TextEditingController(),
      _thumbnail = TextEditingController(),
      _steps = TextEditingController();
  final _grams = <String, TextEditingController>{};
  final _types = <String>{'almuerzo'}, _tags = <String>{};
  final _goals = <String>{'mantener', 'tonificar'};
  String? _uid;
  bool _filled = false;
  String? _editableId, _error;
  String _difficulty = 'Fácil';
  @override
  void dispose() {
    for (final c in [
      _name,
      _minutes,
      _servings,
      _image,
      _thumbnail,
      _steps,
      ..._grams.values,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  void _fill(Map<String, dynamic> data) {
    if (_filled) return;
    _filled = true;
    final recipe = data['recipe'] == null
        ? null
        : Map<String, dynamic>.from(data['recipe'] as Map);
    if (recipe == null) return;
    _editableId = recipe['gym_id'] == null ? null : recipe['id'] as String;
    _name.text = '${recipe['name']}';
    _minutes.text = '${recipe['minutes']}';
    _servings.text = '${recipe['servings']}';
    _image.text = recipe['image_url'] as String? ?? '';
    _thumbnail.text = recipe['thumbnail_url'] as String? ?? '';
    _steps.text = (recipe['instructions'] as List).join('\n');
    _difficulty = recipe['difficulty'] as String? ?? 'Fácil';
    _types.clear();
    _types.addAll((recipe['meal_types'] as List).cast<String>());
    // Vegetariana, sin gluten y alta en proteína las calcula el servidor según
    // los ingredientes; si se guardaran como elegidas, un cambio de ingredientes
    // daría "Las etiquetas no coinciden".
    _tags.addAll(
      (recipe['tags'] as List).cast<String>().where(
        (tag) =>
            !const {'vegetariana', 'sin_gluten', 'alta_proteina'}.contains(tag),
      ),
    );
    _goals.clear();
    _goals.addAll((recipe['recommended_goals'] as List? ?? []).cast<String>());
    for (final i in (recipe['ingredients'] as List? ?? []).map(
      (e) => Map<String, dynamic>.from(e as Map),
    )) {
      if (i['food_id'] != null) {
        _grams[i['food_id'] as String] = TextEditingController(
          text: '${(i['grams'] as num) * (recipe['servings'] as num)}',
        );
      }
    }
  }

  Future<void> _save() async {
    final minutes = int.tryParse(_minutes.text),
        servings = double.tryParse(_servings.text);
    final ingredients = [
      for (final e in _grams.entries)
        {
          'food_id': e.key,
          'grams': double.tryParse(e.value.text.replaceAll(',', '.')),
        },
    ];
    if (_name.text.trim().length < 2 ||
        minutes == null ||
        minutes < 1 ||
        servings == null ||
        servings <= 0 ||
        ingredients.isEmpty ||
        ingredients.any(
          (i) => i['grams'] == null || (i['grams'] as double) <= 0,
        ) ||
        _types.isEmpty ||
        _steps.text.trim().isEmpty ||
        !RegExp(r'^https://.+[.]webp([?].*)?$').hasMatch(_image.text.trim())) {
      setState(
        () => _error = 'Revisa nombre, minutos, porciones, cantidades, pasos y una foto WebP HTTPS.',
      );
      return;
    }
    // Sin el error anterior, se ve el del servidor si lo hay.
    setState(() => _error = null);
    final adapting = _editableId == null && widget.recipeId.isNotEmpty;
    final saved = await ref
        .read(recipeEditorProvider(widget.recipeId).notifier)
        .save(_editableId, {
          'name': _name.text.trim(),
          'minutes': minutes,
          'servings': servings,
          'ingredients': ingredients,
          'instructions': _steps.text
              .split('\n')
              .where((s) => s.trim().isNotEmpty)
              .toList(),
          'meal_types': _types.toList(),
          'tags': _tags.toList(),
          'difficulty': _difficulty,
          'recommended_goals': _goals.toList(),
          'image_url': _image.text.trim(),
          'thumbnail_url': _thumbnail.text.trim(),
        });
    if (!mounted) return;
    if (saved && adapting) {
      // La copia del gimnasio reemplaza a la compartida: si no, los socios verían las dos.
      final hidden = await ref
          .read(adminNutritionRepositoryProvider)
          .habilitarReceta(widget.recipeId, habilitada: false);
      if (!mounted) return;
      if (!hidden.esExito) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Copia guardada. Desactiva la receta original para que no aparezcan las dos.',
            ),
          ),
        );
      }
    }
    if (saved) {
      ref.invalidate(nutricionAdminControllerProvider);
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final uid = ref.watch(identidadSesionProvider).value;
    if (_uid != uid) {
      _uid = uid;
      _filled = false;
      _editableId = null;
      _error = null;
      for (final c in [_name, _image, _thumbnail, _steps]) {
        c.clear();
      }
      for (final c in _grams.values) {
        c.dispose();
      }
      _grams.clear();
      _types.clear();
      _types.add('almuerzo');
      _tags.clear();
      _goals.clear();
      _goals.addAll(['mantener', 'tonificar']);
    }
    final state = ref.watch(recipeEditorProvider(widget.recipeId));
    if (state.data != null) _fill(state.data!);
    return Dialog(
      child: SizedBox(
        width: 640,
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.recipeId.isEmpty
                    ? 'Nueva receta'
                    : 'Editar o adaptar receta',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const Text(
                'Las recetas compartidas se adaptan como una copia de tu gimnasio. Los nutrientes se calculan desde los ingredientes.',
              ),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      if (state.loading) const LinearProgressIndicator(),
                      if (state.data != null) ...[
                        TextField(
                          controller: _name,
                          decoration: const InputDecoration(
                            labelText: 'Nombre',
                          ),
                        ),
                        TextField(
                          controller: _minutes,
                          decoration: const InputDecoration(
                            labelText: 'Minutos',
                          ),
                          keyboardType: TextInputType.number,
                        ),
                        TextField(
                          controller: _servings,
                          decoration: const InputDecoration(
                            labelText: 'Porciones de la receta',
                          ),
                          keyboardType: TextInputType.number,
                        ),
                        TextField(
                          controller: _image,
                          decoration: const InputDecoration(
                            labelText: 'Enlace de la foto WebP',
                          ),
                        ),
                        TextField(
                          controller: _thumbnail,
                          decoration: const InputDecoration(
                            labelText: 'Enlace de miniatura WebP (opcional)',
                          ),
                        ),
                        RecipeChoiceTags(
                          values: const {
                            'desayuno': 'Desayuno',
                            'almuerzo': 'Almuerzo',
                            'cena': 'Cena',
                            'snack': 'Snack',
                          },
                          selected: _types,
                          onToggle: (key, v) => setState(() {
                            if (v) {
                              _types.add(key);
                            } else {
                              _types.remove(key);
                            }
                          }),
                        ),
                        DropdownButtonFormField<String>(
                          initialValue: _difficulty,
                          decoration: const InputDecoration(
                            labelText: 'Dificultad',
                          ),
                          items: [
                            for (final d in ['Fácil', 'Media', 'Avanzada'])
                              DropdownMenuItem(value: d, child: Text(d)),
                          ],
                          onChanged: (v) => setState(() => _difficulty = v!),
                        ),
                        RecipeChoiceTags(
                          values: const {'economica': 'Económica'},
                          selected: _tags,
                          onToggle: (key, v) => setState(() {
                            if (v) {
                              _tags.add(key);
                            } else {
                              _tags.remove(key);
                            }
                          }),
                        ),
                        const Text(
                          'Vegetariana, sin gluten y alta en proteína se marcan solas según los ingredientes.',
                        ),
                        RecipeChoiceTags(
                          values: NutritionCalculator.goals,
                          selected: _goals,
                          onToggle: (key, v) => setState(() {
                            if (v) {
                              _goals.add(key);
                            } else {
                              _goals.remove(key);
                            }
                          }),
                        ),
                        TextField(
                          controller: _steps,
                          maxLines: 4,
                          decoration: const InputDecoration(
                            labelText: 'Preparación: un paso por línea',
                          ),
                        ),
                        RecipeIngredientPicker(
                          foods: (state.data!['foods'] as List)
                              .map((e) => Map<String, dynamic>.from(e as Map))
                              .toList(),
                          controllers: _grams,
                          onToggle: (id, selected) => setState(() {
                            if (selected) {
                              _grams[id] = TextEditingController();
                            } else {
                              _grams.remove(id)?.dispose();
                            }
                          }),
                        ),
                      ],
                      if (_error != null || state.error != null)
                        Text(_error ?? state.error!),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: state.loading || state.saving ? null : _save,
                child: Text(state.saving ? 'Guardando…' : 'Guardar receta'),
              ),
              TextButton(
                onPressed: state.saving ? null : () => Navigator.pop(context),
                child: const Text('Cancelar'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
