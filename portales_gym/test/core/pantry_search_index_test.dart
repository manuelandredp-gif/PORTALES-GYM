import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/core/models/pantry.dart';
import 'package:portales_gym/socio/features/nutrition/nutrition_extras.dart';

void main() {
  test(
    'indexed pantry keeps a stable immutable catalog and matching order',
    () {
      final rows = [
        const PantryFood(id: 'p', name: 'Plátano de la isla', group: 'Frutas'),
        const PantryFood(id: 'f', name: 'Frejol negro', group: 'Legumbres'),
        const PantryFood(id: 'b', name: 'Frijol blanco', group: 'Legumbres'),
      ];
      final index = PantrySearchIndex(rows);
      rows.clear();
      expect(index.search('', '', null).total, 3);
      expect(index.groups, ['Frutas', 'Legumbres']);
      expect(index.search('  PLATANO   isla ', '', 'p,f').foods.single.id, 'p');
      expect(
        index.search('frijol', 'Legumbres', null).foods.map((food) => food.id),
        ['f', 'b'],
      );
      expect(index.search('frijol', 'Legumbres', 'b').foods.single.id, 'b');
      expect(index.search('', '', '').foods, isEmpty);
      expect(index.search('frijol', 'Frutas', null).foods, isEmpty);
      expect(() => index.groups.clear(), throwsUnsupportedError);
      expect(
        () => index.search('', '', null).foods.clear(),
        throwsUnsupportedError,
      );
    },
  );

  test(
    'refresh replaces the cached pantry index instead of keeping old foods',
    () async {
      var rows = <Map<String, dynamic>>[
        {'id': 'p', 'name': 'Plátano', 'food_group': 'Frutas'},
      ];
      final container = ProviderContainer.test(
        overrides: [pantryFoodsProvider.overrideWith((ref) async => rows)],
      );
      await container.read(pantryFoodsProvider.future);
      final before = container.read(pantryFoodIndexProvider).requireValue;
      expect(before.search('platano', '', null).foods.single.id, 'p');
      rows = [
        {'id': 'a', 'name': 'Arroz', 'food_group': 'Cereales'},
      ];
      container.invalidate(pantryFoodsProvider);
      await container.read(pantryFoodsProvider.future);
      final after = container.read(pantryFoodIndexProvider).requireValue;
      expect(identical(before, after), isFalse);
      expect(after.search('platano', '', null).foods, isEmpty);
      expect(after.search('', '', null).foods.single.id, 'a');
      expect(after.groups, ['Cereales']);
      expect(before.search('', '', null).foods.single.id, 'p');
    },
  );
}
