/// Nutrient facts per 100 g, for the preparation state shown to the member.
class ExtraFood {
  const ExtraFood({
    required this.id,
    required this.name,
    required this.group,
    required this.state,
    required this.source,
    required this.kcal,
    required this.protein,
    required this.carbs,
    required this.fat,
  });
  final String id, name, group, state, source;
  final double kcal, protein, carbs, fat;
  factory ExtraFood.fromJson(Map<String, dynamic> json) {
    for (final key in ['kcal', 'protein_g', 'carbs_g', 'fat_g']) {
      final value = (json[key] as num).toDouble();
      if (!value.isFinite ||
          value < 0 ||
          (value * 100 - (value * 100).round()).abs() > 1e-6) {
        throw const FormatException('Invalid reviewed food facts');
      }
    }
    return ExtraFood(
      id: json['id'] as String,
      name: json['name'] as String,
      group: json['food_group'] as String,
      state: json['preparation_state'] as String,
      source: json['source_url'] as String,
      kcal: (json['kcal'] as num).toDouble(),
      protein: (json['protein_g'] as num).toDouble(),
      carbs: (json['carbs_g'] as num).toDouble(),
      fat: (json['fat_g'] as num).toDouble(),
    );
  }
  Map<String, Object> toJson() => {
    'id': id,
    'name': name,
    'food_group': group,
    'preparation_state': state,
    'source_url': source,
    'kcal': kcal,
    'protein_g': protein,
    'carbs_g': carbs,
    'fat_g': fat,
  };
}

/// Hundredths of a gram avoid hidden precision between the scale and the UI.
class MealExtra {
  const MealExtra({required this.food, required this.gramHundredths});
  final ExtraFood food;
  final int gramHundredths;
  double get grams => gramHundredths / 100;
  double _amount(double per100g) =>
      (((per100g * 100).round() * gramHundredths + 5000) ~/ 10000) / 100;
  double get kcal => _amount(food.kcal);
  double get protein => _amount(food.protein);
  double get carbs => _amount(food.carbs);
  double get fat => _amount(food.fat);
  factory MealExtra.fromJson(Map<String, dynamic> json) {
    final grams = (json['grams'] as num).toDouble();
    if (!grams.isFinite ||
        grams < .01 ||
        grams > 2000 ||
        (grams * 100 - (grams * 100).round()).abs() > 1e-6) {
      throw const FormatException('Invalid extra ingredient weight');
    }
    final extra = MealExtra(
      food: ExtraFood.fromJson(Map<String, dynamic>.from(json['food'] as Map)),
      gramHundredths: ((json['grams'] as num) * 100).round(),
    );
    for (final (key, value) in [
      ('kcal', extra.kcal),
      ('protein_g', extra.protein),
      ('carbs_g', extra.carbs),
      ('fat_g', extra.fat),
    ]) {
      if (json.containsKey(key) &&
          ((json[key] as num) * 100).round() != (value * 100).round()) {
        throw const FormatException('Extra nutrient calculation mismatch');
      }
    }
    return extra;
  }
  Map<String, Object> toJson() => {'food': food.toJson(), 'grams': grams};
  Map<String, Object> toWriteJson() => {'food_id': food.id, 'grams': grams};
}

int? parseExtraGrams(String text) {
  final value = text.trim().replaceAll(',', '.');
  if (!RegExp(r'^\d+(?:\.\d{1,2})?$').hasMatch(value)) return null;
  final parts = value.split('.');
  final whole = int.tryParse(parts.first);
  if (whole == null || whole > 2000) return null;
  final result =
      whole * 100 +
      int.parse(parts.length == 1 ? '0' : parts[1].padRight(2, '0'));
  return result >= 1 && result <= 200000 ? result : null;
}

String nutritionDateKey(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
DateTime nutritionWeekStart(DateTime date) =>
    DateTime(date.year, date.month, date.day - (date.weekday - 1));

bool isCurrentNutritionWeek(DateTime date, DateTime today) =>
    nutritionWeekStart(date) == nutritionWeekStart(today);
