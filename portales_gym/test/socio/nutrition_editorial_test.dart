import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/core/models/nutrition.dart';
import 'package:portales_gym/core/models/meal_extra.dart';
import 'package:portales_gym/design_system/design_system.dart';
import 'package:portales_gym/shared/privacy/privacy_screen.dart';
import 'package:portales_gym/socio/features/nutrition/food_art.dart';
import 'package:portales_gym/socio/features/nutrition/nutrition_extras.dart';
import 'package:portales_gym/socio/features/nutrition/recipe_actions.dart';
import 'package:portales_gym/socio/features/nutrition/recipe_catalog_screen.dart';
import 'package:portales_gym/socio/features/nutrition/recipe_presentation.dart';

import '../support/layout_previews.dart';

Recipe loadRecipe() {
  final rows = (jsonDecode(
    File('../supabase/seed/nutrition/recipes.json').readAsStringSync(),
  ) as List).cast<Map<String, dynamic>>();
  final row = rows.firstWhere(
    (r) => (r['name'] as String).contains('Bonito con quinua'),
  );
  final nutrients = row['nutrition_per_serving'] as Map<String, dynamic>;
  return Recipe.fromJson({
    ...row,
    'kcal': nutrients['kcal'],
    'protein_g': nutrients['protein'],
    'carbs_g': nutrients['carbs'],
    'fat_g': nutrients['fat'],
  });
}

void main() {
  setUpAll(loadPreviewFonts);
  test(
    'food illustrations use word boundaries and keep unknown foods neutral',
    () {
      expect(ingredientArt('Papa amarilla sin cáscara'), 11);
      expect(ingredientArt('Papaya'), 31);
      expect(ingredientArt('Aceite vegetal de oliva extravirgen'), 4);
      expect(ingredientArt('Ajo sin cáscara'), 42);
      expect(preparationArt('Cocina el ajo picado con el aceite pesado.'), 27);
      expect(ingredientArt('Arroz blanco cocido'), 8);
      expect(ingredientArt('Pescado bonito fresco (músculo claro)'), 5);
      expect(ingredientArt('Almendras'), 21);
      expect(ingredientArt('Ingrediente desconocido'), isNull);
      expect(ingredientArt('papaya, papas amarillas'), 11);
      expect(ingredientArt('Superarroz y arroz blanco'), 8);
      expect(ingredientArt('Superarroz'), isNull);
      expect(ingredientArt('Arrozzz'), isNull);
      expect(ingredientArt('Ajoss'), isNull);
      expect(ingredientArt('Ajoss y ajo'), 42);
    },
  );
  test(
    'editorial figures and copied recipe use the actual scaled meal and extras',
    () {
      final recipe = Recipe(
        id: 'r',
        name: 'Pollo y arroz',
        kcal: 520,
        protein: 35,
        carbs: 65,
        fat: 13,
        minutes: 25,
        instructions: ['Pesa y cocina.'],
        mealTypes: ['almuerzo'],
      );
      final meal = PlannedMeal(
        id: 'm',
        type: 'almuerzo',
        recipe: recipe,
        multiplier: 2,
        extras: [
          const MealExtra(
            gramHundredths: 1000,
            food: ExtraFood(
              id: 'oil',
              name: 'Aceite',
              group: 'Aceites',
              state: 'Listo',
              source: 'https://test.example',
              kcal: 883,
              protein: 0,
              carbs: 0,
              fat: 99.8,
            ),
          ),
        ],
      );
      final data = RecipePresentation(recipe, meal: meal);
      expect(data.energy, '1128.30');
      expect(data.protein, '70.0');
      expect(data.portion, '2.00');
      expect(data.copyText, contains('Extra: Aceite: 10.00 g'));
      expect(data.copyText, contains('1128.30 kcal'));
    },
  );
  for (final (width, height, scale) in const [
    (390.0, 844.0, 1.0),
    (320.0, 800.0, 2.0),
    (1080.0, 1900.0, 1.0),
  ]) {
    testWidgets('recipe editorial layout $width at text scale $scale', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, height);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final recipe = loadRecipe();
      String? copied;
      Uri? source;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            recipeDetailProvider.overrideWith((ref, id) async => recipe),
            recipeFavoritesProvider.overrideWith((ref) async => <String>{}),
            recipeClipboardWriterProvider.overrideWithValue(
              (text) async => copied = text,
            ),
            externalDocumentOpenerProvider.overrideWithValue((uri) async {
              source = uri;
              return true;
            }),
          ],
          child: RepaintBoundary(
            key: const ValueKey('preview'),
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: TemaSocio.oscuro,
              home: RecipeDetailScreen(recipeId: recipe.id),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        for (final element in find.byType(Image).evaluate()) {
          await precacheImage((element.widget as Image).image, element);
        }
      });
      await tester.pumpAndSettle();
      expect(find.text('Metas de la receta'), findsOneWidget);
      expect(find.text('Ingredientes'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await captureLayoutPreview(tester, 'comidas-$width-$scale');
      await tester.tap(find.byTooltip('Compartir o copiar receta'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Copiar receta'));
      await tester.pumpAndSettle();
      expect(copied, contains(recipe.name));
      await tester.ensureVisible(find.text('Ver tablas INS'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ver tablas INS'));
      await tester.pumpAndSettle();
      expect(source?.host, 'tablasperuanas.ins.gob.pe');
      expect(tester.takeException(), isNull);
      if (width < 600) {
        await captureLayoutPreview(tester, 'comidas-notas-$width-$scale');
      }
    });
  }
}
