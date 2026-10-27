import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/core/errors/result.dart';
import 'package:portales_gym/core/models/meal_extra.dart';
import 'package:portales_gym/core/models/nutrition.dart';
import 'package:portales_gym/design_system/design_system.dart';
import 'package:portales_gym/data/providers.dart';
import 'package:portales_gym/socio/features/nutrition/recipe_catalog_screen.dart';
import 'package:portales_gym/socio/features/nutrition/meal_extras_editor.dart';
import 'package:portales_gym/socio/features/nutrition/nutrition_extras.dart';

import '../support/layout_previews.dart';

const oil = ExtraFood(
  id: 'oil',
  name: 'Aceite de oliva',
  group: 'Aceites',
  state: 'Listo para consumir',
  source: 'https://test.example',
  kcal: 883,
  protein: 0,
  carbs: 0,
  fat: 99.8,
);
final recipe = Recipe(
  id: 'recipe',
  name: 'Plato de prueba',
  kcal: 500,
  protein: 35,
  carbs: 50,
  fat: 15,
  minutes: 10,
  instructions: [],
  mealTypes: ['almuerzo'],
);
void main() {
  setUpAll(loadPreviewFonts);
  testWidgets(
    'a different account cannot inherit an unfinished recipe calculation',
    (tester) async {
      final identities = StreamController<String?>.broadcast();
      addTearDown(identities.close);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            identidadSesionProvider.overrideWith((ref) async* {
              yield 'member-a';
              yield* identities.stream;
            }),
            recipeDetailProvider.overrideWith((ref, id) async => recipe),
            recipeFavoritesProvider.overrideWith((ref) async => <String>{}),
            extraFoodsProvider.overrideWith((ref) async => [oil]),
          ],
          child: MaterialApp(
            theme: TemaSocio.oscuro,
            home: const RecipeDetailScreen(recipeId: 'recipe'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Personalizar porción'));
      await tester.tap(find.text('Personalizar porción'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Añadir ingrediente'));
      await tester.tap(find.text('Añadir ingrediente'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Aceite de oliva'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField), '13,25');
      await tester.tap(find.text('Añadir'));
      await tester.pumpAndSettle();
      expect(find.text('Tu porción: 617.00 kcal'), findsOneWidget);
      identities.add('member-b');
      await tester.pumpAndSettle();
      expect(find.text('Tu porción: 500.00 kcal'), findsOneWidget);
      expect(find.text('Tu porción: 617.00 kcal'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
  testWidgets(
    'adds weighed ingredients and saves updated portion without changing recipe',
    (tester) async {
      List<MealExtra>? saved;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            extraFoodsProvider.overrideWith((ref) async => [oil]),
          ],
          child: MaterialApp(
            theme: TemaSocio.oscuro,
            home: Scaffold(
              body: SingleChildScrollView(
                child: MealExtrasEditor(
                  meal: PlannedMeal(
                    id: '1:2',
                    type: 'almuerzo',
                    recipe: recipe,
                    multiplier: 1,
                  ),
                  otherMealsKcal: 1500,
                  targetKcal: 2000,
                  onSave: (extras) async {
                    saved = extras;
                    return Result.ok();
                  },
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Añadir ingrediente'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Aceite de oliva'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField), '13,25');
      await tester.tap(find.text('Añadir'));
      await tester.pumpAndSettle();
      expect(find.text('Tu porción: 617.00 kcal'), findsOneWidget);
      expect(find.textContaining('tu día suma 2117.00 kcal'), findsOneWidget);
      await tester.ensureVisible(find.text('Guardar añadidos de esta comida'));
      await tester.tap(find.text('Guardar añadidos de esta comida'));
      await tester.pumpAndSettle();
      expect(saved!.single.grams, 13.25);
      expect(recipe.kcal, 500);
      expect(recipe.ingredients, isEmpty);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'ingredient search fits a narrow phone with large text and keyboard',
    (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            extraFoodsProvider.overrideWith((ref) async => [oil]),
          ],
          child: MaterialApp(
            theme: TemaSocio.oscuro,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.linear(2),
                viewInsets: const EdgeInsets.only(bottom: 300),
              ),
              child: child!,
            ),
            home: Scaffold(
              body: SingleChildScrollView(
                child: MealExtrasEditor(
                  meal: PlannedMeal(
                    id: 'meal',
                    type: 'almuerzo',
                    recipe: recipe,
                    multiplier: 1,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Añadir ingrediente'));
      await tester.tap(find.text('Añadir ingrediente'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'aceite');
      await tester.pumpAndSettle();
      expect(find.text('Aceite de oliva'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
