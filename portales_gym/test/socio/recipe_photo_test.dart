import 'package:flutter/services.dart';
import 'package:portales_gym/data/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:portales_gym/design_system/design_system.dart';
import 'package:portales_gym/socio/features/nutrition/recipe_catalog_screen.dart';
import 'package:portales_gym/socio/features/nutrition/nutrition_controller.dart';

import '../support/layout_previews.dart';

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:portales_gym/socio/features/nutrition/recipe_hero.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/core/models/nutrition.dart';
import 'package:portales_gym/socio/features/nutrition/recipe_photo.dart';
import 'package:portales_gym/socio/features/nutrition/recipe_photo_catalog.dart';
import 'package:portales_gym/socio/features/nutrition/nutrition_screen.dart';

import '../support/preview_repositories.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadPreviewFonts);
  final recipes = (jsonDecode(
    File('../supabase/seed/nutrition/recipes.json').readAsStringSync(),
  ) as List).cast<Map<String, dynamic>>();
  final provenance = {
    for (final entry in (jsonDecode(
      File('../RECURSOS_FOTOGRAFICOS_RECETAS.json').readAsStringSync(),
    ) as List).cast<Map<String, dynamic>>())
      entry['id'] as String: entry,
  };

  test(
    '1255 recipes have explicit bundled photos; references retain credits',
    () async {
      final bundled = (await AssetManifest.loadFromAssetBundle(rootBundle))
          .listAssets();
      expect(
        bundled.where((p) => p.startsWith('assets/images/recipes/thumbs/')),
        isEmpty,
      );
      expect(recipes.length, 1255);
      final assets = <String>{};
      for (var index = 0; index < recipes.length; index++) {
        final row = recipes[index];
        final asset = RecipePhotoCatalog.asset(row['id'], row['name']);
        expect(asset, isNotNull, reason: row['name']);
        expect(File(asset!).existsSync(), isTrue, reason: asset);
        expect(bundled, contains(asset));
        expect(RecipePhotoCatalog.asset('legacy', row['name']), asset);
        if (!provenance[row['id']]!.containsKey('reference_family')) {
          expect(assets.add(asset), isTrue, reason: row['name']);
          expect(RecipePhotoCatalog.reference(row['id'], row['name']), isNull);
        } else {
          final credit = RecipePhotoCatalog.reference(row['id'], row['name']);
          expect(credit, isNotNull);
          expect(credit!.author, isNotEmpty);
          expect(credit.license, anyOf(startsWith('CC BY'), 'CC0'));
          expect(
            credit.sourceUrl,
            startsWith('https://commons.wikimedia.org/'),
          );
          expect(RecipePhotoCatalog.reference('legacy', row['name']), credit);
        }
      }
      expect(
        RecipePhotoCatalog.asset('unknown', 'Pollo con una salsa nueva'),
        isNull,
      );
    },
  );

  for (final height in [180.0, 280.0]) {
    testWidgets(
      'Offline recipe source retains the original at height $height',
      (tester) async {
        final row = recipes[300];
        final recipe = Recipe.fromJson(row);
        final original = RecipePhotoCatalog.asset(recipe.id, recipe.name);
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: RecipePhoto(recipe: recipe, height: height),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final provider =
            tester.widget<Image>(find.byType(Image)).image as ResizeImage;
        expect((provider.imageProvider as AssetImage).assetName, original);
        expect(provider.width, height < 220 ? 360 : 720);
        await tester.runAsync(
          () =>
              precacheImage(provider, tester.element(find.byType(RecipePhoto))),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  testWidgets('An unknown dish never borrows another recipe photo', (
    tester,
  ) async {
    final recipe = Recipe.fromJson({
      'id': 'new-recipe',
      'name': 'Plato nuevo',
      'image_url': 'http://example.invalid/insecure.jpg',
    });
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: RecipePhoto(recipe: recipe)),
      ),
    );
    expect(find.text('Foto pendiente'), findsOneWidget);
    expect(find.byType(Image), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('HTTPS photo failures retain the recipe fallback', (
    tester,
  ) async {
    final recipe = Recipe.fromJson({
      'id': 'new-recipe',
      'name': 'Plato nuevo',
      'image_url': 'https://example.invalid/missing.jpg',
    });
    expect(recipe.imageUrl, 'https://example.invalid/missing.jpg');
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: RecipePhoto(recipe: recipe)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Foto pendiente'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets('New recipe and photograph credits at scale $scale', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final row = recipes[250];
      final nutrients = row['nutrition_per_serving'] as Map<String, dynamic>;
      final recipe = Recipe.fromJson({
        ...row,
        'kcal': nutrients['kcal'],
        'protein_g': nutrients['protein'],
        'carbs_g': nutrients['carbs'],
        'fat_g': nutrients['fat'],
      });
      await tester.pumpWidget(
        RepaintBoundary(
          key: const ValueKey('preview'),
          child: MaterialApp(
            theme: TemaSocio.oscuro,
            home: Scaffold(
              appBar: AppBar(title: Text(recipe.name)),
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(18),
                child: RecipePreparation(recipe: recipe),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final photo = tester.widget<Image>(find.byType(Image).first).image;
      final imageContext = tester.element(find.byType(Image).first);
      await tester.runAsync(() => precacheImage(photo, imageContext));
      await tester.pumpAndSettle();
      await captureLayoutPreview(tester, 'receta-nueva-$scale');
      if (RecipePhotoCatalog.reference(recipe.id, recipe.name) != null) {
        await tester.tap(find.byTooltip('Foto de referencia y créditos'));
        await tester.pumpAndSettle();
        expect(find.text('Fotografía de referencia'), findsOneWidget);
        expect(find.text('Cerrar'), findsOneWidget);
        await captureLayoutPreview(tester, 'creditos-foto-$scale');
        await tester.tap(find.text('Cerrar'));
        await tester.pumpAndSettle();
        expect(find.text('Fotografía de referencia'), findsNothing);
      } else {
        expect(find.byTooltip('Foto de referencia y créditos'), findsNothing);
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('Full catalog photos, search and detail at scale $scale', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final catalog = recipes.map((row) {
        final nutrients = row['nutrition_per_serving'] as Map<String, dynamic>;
        return Recipe.fromJson({
          ...row,
          'kcal': nutrients['kcal'],
          'protein_g': nutrients['protein'],
          'carbs_g': nutrients['carbs'],
          'fat_g': nutrients['fat'],
        });
      }).toList();
      final router = GoRouter(
        initialLocation: '/recetas',
        routes: [
          GoRoute(
            path: '/recetas',
            builder: (_, _) => const RecipeCatalogScreen(),
          ),
          GoRoute(
            path: '/recetas/:id',
            builder: (_, state) =>
                RecipeDetailScreen(recipeId: state.pathParameters['id']!),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            recipeCatalogProvider.overrideWith(
              () => FixedRecipeCatalog(catalog),
            ),
            identidadSesionProvider.overrideWith((_) async* {
              yield 'preview-user';
            }),
            recipeDetailProvider.overrideWith(
              (_, id) async => catalog.singleWhere((r) => r.id == id),
            ),
          ],
          child: RepaintBoundary(
            key: const ValueKey('preview'),
            child: MaterialApp.router(
              debugShowCheckedModeBanner: false,
              theme: TemaSocio.oscuro,
              routerConfig: router,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(RecipePhotoCard).evaluate().length, lessThan(50));
      final searchedRecipe = catalog.singleWhere(
        (recipe) => recipe.name == 'Leche con avena',
      );
      await tester.enterText(find.byType(TextField), 'Leche con avena');
      await tester.pumpAndSettle();
      final card = find.byType(RecipePhotoCard);
      await tester.scrollUntilVisible(
        card,
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(
        tester.widget<RecipePhoto>(find.byType(RecipePhoto)).recipe.id,
        searchedRecipe.id,
      );
      final images = tester
          .widgetList<Image>(find.byType(Image))
          .map((i) => i.image)
          .toSet();
      final imageContext = tester.element(find.byType(Image).first);
      await tester.runAsync(
        () => Future.wait(images.map((i) => precacheImage(i, imageContext))),
      );
      await tester.pumpAndSettle();
      await captureLayoutPreview(tester, 'recetario-fotos-$scale');
      await tester.tap(card);
      await tester.pumpAndSettle();
      expect(find.byType(RecipeDetailScreen), findsOneWidget);
      final heroPhoto = find.descendant(
        of: find.byType(RecipeHero),
        matching: find.byType(RecipePhoto),
      );
      await tester.scrollUntilVisible(
        heroPhoto,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(
        tester.widget<RecipePhoto>(heroPhoto).recipe.id,
        searchedRecipe.id,
      );
      expect(
        tester
            .widgetList<RecipePhoto>(find.byType(RecipePhoto))
            .every((photo) => photo.recipe.id == searchedRecipe.id),
        isTrue,
      );
      expect(tester.takeException(), isNull);
    });
  }
}
