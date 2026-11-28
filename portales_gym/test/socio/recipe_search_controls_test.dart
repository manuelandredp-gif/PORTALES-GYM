import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/core/models/nutrition.dart';
import 'package:portales_gym/design_system/design_system.dart';
import 'package:portales_gym/socio/features/nutrition/nutrition_controller.dart';
import 'package:portales_gym/socio/features/nutrition/nutrition_extras.dart';
import 'package:portales_gym/socio/features/nutrition/recipe_catalog_screen.dart';

import '../support/preview_repositories.dart';

void main() {
  testWidgets(
    'debounced search, immediate clear and reset retain all filters and recipes',
    (tester) async {
      tester.view.physicalSize = const Size(390, 1800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final recipes = [
        previewRecipe,
        Recipe(
          id: 'oats',
          name: 'Avena con fruta',
          kcal: 300,
          protein: 10,
          carbs: 45,
          fat: 8,
          minutes: 10,
          instructions: const [],
          mealTypes: const ['desayuno'],
        ),
      ];
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            recipeCatalogProvider.overrideWith(
              () => FixedRecipeCatalog(recipes),
            ),
            recipeFavoritesProvider.overrideWith((_) async => {}),
          ],
          child: MaterialApp(
            theme: TemaSocio.oscuro,
            home: const RecipeCatalogScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('2 recetas encontradas'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'pollo');
      await tester.pump(const Duration(milliseconds: 199));
      expect(find.text('2 recetas encontradas'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 1));
      expect(find.text('1 receta encontrada'), findsOneWidget);
      await tester.tap(find.byTooltip('Borrar búsqueda'));
      await tester.pumpAndSettle();
      expect(find.text('2 recetas encontradas'), findsOneWidget);
      await tester.tap(find.byTooltip('Tiempo máximo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hasta 15 min'));
      await tester.pumpAndSettle();
      expect(find.text('1 receta encontrada'), findsOneWidget);
      await tester.tap(find.text('Limpiar filtros'));
      await tester.pumpAndSettle();
      expect(find.text('2 recetas encontradas'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'cancelled');
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull);
    },
  );
}
