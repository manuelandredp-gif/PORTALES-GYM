import 'package:flutter/material.dart';

class RecipeChoiceTags extends StatelessWidget {
  const RecipeChoiceTags({
    super.key,
    required this.values,
    required this.selected,
    required this.onToggle,
  });
  final Map<String, String> values;
  final Set<String> selected;
  final void Function(String, bool) onToggle;
  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final item in values.entries)
        FilterChip(
          label: Text(item.value),
          selected: selected.contains(item.key),
          onSelected: (v) => onToggle(item.key, v),
        ),
    ],
  );
}
