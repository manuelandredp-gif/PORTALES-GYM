import 'package:flutter/material.dart';

class RecipeIngredientPicker extends StatelessWidget {
  const RecipeIngredientPicker({
    super.key,
    required this.foods,
    required this.controllers,
    required this.onToggle,
  });
  final List<Map<String, dynamic>> foods;
  final Map<String, TextEditingController> controllers;
  final void Function(String, bool) onToggle;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final food in foods)
        Column(
          children: [
            CheckboxListTile(
              title: Text(food['name'] as String),
              value: controllers.containsKey(food['id']),
              onChanged: (v) => onToggle(food['id'] as String, v == true),
            ),
            if (controllers.containsKey(food['id']))
              TextField(
                controller: controllers[food['id']],
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Gramos para toda la receta',
                ),
              ),
          ],
        ),
    ],
  );
}
