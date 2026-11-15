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
  ) => PantrySearchIndex(all).search(query, group, selected);
  const PantrySearchResult._(this.groups, this.total, this.foods);
  final List<String> groups;
  final List<PantryFood> foods;
  final int total;
}

/// Immutable catalog snapshot: normalize names once, not once per search term.
class PantrySearchIndex {
  PantrySearchIndex(Iterable<PantryFood> foods)
    : _entries = List.unmodifiable(
        foods.map((food) => (food: food, name: pantrySearchText(food.name))),
      ) {
    groups = List.unmodifiable(_entries.map((row) => row.food.group).toSet());
  }

  static final _spaces = RegExp(r'\s+');
  final List<({PantryFood food, String name})> _entries;
  late final List<String> groups;

  PantrySearchResult search(String query, String group, String? selected) {
    final ids = selected?.split(',').toSet();
    final terms = pantrySearchText(query).split(_spaces);
    return PantrySearchResult._(
      groups,
      _entries.length,
      List.unmodifiable([
        for (final row in _entries)
          if ((group.isEmpty || row.food.group == group) &&
              (ids == null || ids.contains(row.food.id)) &&
              terms.every(row.name.contains))
            row.food,
      ]),
    );
  }
}
