class PantrySelection {
  PantrySelection({Iterable<String> foodIds = const [], this.strict = false})
    : foodIds = Set.unmodifiable(foodIds);
  final Set<String> foodIds;
  final bool strict;
  factory PantrySelection.fromJson(Map<String, dynamic> json) =>
      PantrySelection(
        foodIds: (json['food_ids'] as List? ?? const []).whereType<String>(),
        strict: json['strict'] == true,
      );
}

class PantryFood {
  const PantryFood({required this.id, required this.name, required this.group});
  final String id, name, group;
  factory PantryFood.fromJson(Map<String, dynamic> json) => PantryFood(
    id: json['id'] as String,
    name: json['name'] as String,
    group: json['food_group'] as String,
  );
}

String pantrySearchText(String value) {
  var result = value.toLowerCase().trim();
  const accents = {
    'á': 'a',
    'é': 'e',
    'í': 'i',
    'ó': 'o',
    'ú': 'u',
    'ü': 'u',
    'ñ': 'n',
  };
  for (final entry in accents.entries) {
    result = result.replaceAll(entry.key, entry.value);
  }
  return result.replaceAll('frijol', 'frejol');
}

class PantrySearchResult {
  factory PantrySearchResult(
    List<PantryFood> all,
    String query,
    String group,
    String? selected,
  ) {
    final ids = selected?.split(',').toSet();
    final terms = pantrySearchText(query).split(RegExp(r'\s+'));
    return PantrySearchResult._(
      List.unmodifiable(all.map((f) => f.group).toSet()),
      all.length,
      List.unmodifiable(
        all.where(
          (food) =>
              (group.isEmpty || food.group == group) &&
              (ids == null || ids.contains(food.id)) &&
              terms.every((term) => pantrySearchText(food.name).contains(term)),
        ),
      ),
    );
  }
  const PantrySearchResult._(this.groups, this.total, this.foods);
  final List<String> groups;
  final List<PantryFood> foods;
  final int total;
}
