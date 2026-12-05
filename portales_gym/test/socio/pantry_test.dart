import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/core/domain/services/recipe_discovery.dart';
import 'package:portales_gym/core/errors/failure.dart';
import 'package:portales_gym/core/errors/result.dart';
import 'package:portales_gym/core/models/nutrition.dart';
import 'package:portales_gym/core/models/pantry.dart';
import 'package:portales_gym/core/repositories/nutrition_extras_repository.dart';
import 'package:portales_gym/data/providers.dart';
import 'package:portales_gym/design_system/design_system.dart';
import 'package:portales_gym/socio/features/nutrition/nutrition_extras.dart';
import 'package:portales_gym/socio/features/nutrition/pantry_controller.dart';
import 'package:portales_gym/socio/features/nutrition/pantry_food_picker.dart';
import 'package:portales_gym/socio/features/nutrition/pantry_screen.dart';

import '../support/layout_previews.dart';

class _Repository implements NutritionExtrasRepository {
  final pending = Completer<Result<void>>();
  PantrySelection? saved;
  @override
  Future<Result<PantrySelection>> loadPantry() async =>
      Exito(PantrySelection());
  @override
  Future<Result<void>> savePantry(PantrySelection selection) {
    saved = selection;
    return pending.future;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('pantry screen has an accessible save action on a narrow phone', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await loadPreviewFonts();
    final repo = _Repository();
    final foods = [
      for (final (id, name, group) in [
        (
          '41ad46e7-85e9-5318-b667-9f38e4d936b4',
          'Zapallo macre',
          'VERDURAS, HORTALIZAS Y DERIVADOS',
        ),
        (
          'a677af8a-1be9-5c57-8f86-fc495c85c19b',
          'Zapallo loche',
          'VERDURAS, HORTALIZAS Y DERIVADOS',
        ),
        (
          '55887c04-0b9d-584c-9324-17eb63627fd0',
          'Zapallo italiano',
          'VERDURAS, HORTALIZAS Y DERIVADOS',
        ),
        (
          'e9cbeea3-5613-59de-94c7-98c748e4a7f9',
          'Zapallo criollo',
          'VERDURAS, HORTALIZAS Y DERIVADOS',
        ),
        (
          '9335e456-6ea6-59f2-a7cd-90bb8e957292',
          'Zapallo ombligo',
          'VERDURAS, HORTALIZAS Y DERIVADOS',
        ),
        (
          '05168fe0-0583-5bc3-b7a8-ac92bd6b509a',
          'Arroz blanco corriente',
          'Cereales',
        ),
        ('oats', 'Avena', 'Cereales'),
        ('chicken', 'Pollo', 'Carnes'),
        ('banana', 'Plátano', 'Frutas'),
        ('lentils', 'Lentejas', 'Legumbres'),
      ])
        <String, dynamic>{'id': id, 'name': name, 'food_group': group},
      for (var index = 0; index < 1116; index++)
        <String, dynamic>{
          'id': 'other-$index',
          'name': 'Alimento $index',
          'food_group': 'Misceláneos',
        },
    ];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          identidadSesionProvider.overrideWith((ref) async* {
            yield 'a';
          }),
          nutritionExtrasRepositoryProvider.overrideWithValue(repo),
          pantryFoodsProvider.overrideWith((ref) async => foods),
        ],
        child: MaterialApp(
          theme: TemaSocio.oscuro,
          home: const RepaintBoundary(
            key: ValueKey('preview'),
            child: PantryScreen(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('1126 alimentos disponibles'), findsOneWidget);
    expect(find.byType(CheckboxListTile).evaluate().length, lessThan(20));
    expect(find.text('Guardar y actualizar mi plan'), findsOneWidget);
    expect(
      tester.getRect(find.text('Guardar y actualizar mi plan')).bottom,
      lessThan(844),
    );
    expect(tester.takeException(), isNull);
    Future<void> capturePantry(String name) async {
      await tester.runAsync(() async {
        final context = tester.element(find.byType(Scaffold));
        await Future.wait([
          for (final image in tester.widgetList<Image>(find.byType(Image)))
            precacheImage(image.image, context),
        ]);
      });
      await tester.pumpAndSettle();
      await captureLayoutPreview(tester, name);
    }

    await capturePantry('pantry-mobile');

    await tester.enterText(find.byType(TextField), 'zapallo');
    await tester.pumpAndSettle();
    for (final name in const [
      'Zapallo macre',
      'Zapallo loche',
      'Zapallo italiano',
      'Zapallo criollo',
    ]) {
      expect(
        find.descendant(
          of: find.widgetWithText(CheckboxListTile, name),
          matching: find.byType(Image),
        ),
        findsOneWidget,
      );
    }
    await capturePantry('pantry-zapallos');

    await tester.enterText(find.byType(TextField), 'zapallo ombligo');
    await tester.pumpAndSettle();
    final ombligo = find.widgetWithText(CheckboxListTile, 'Zapallo ombligo');
    expect(
      find.descendant(of: ombligo, matching: find.byType(Image)),
      findsOneWidget,
    );
    expect(find.text('Verduras · Ilustración IA'), findsOneWidget);
    expect(find.text('1 resultado'), findsOneWidget);
    await capturePantry('pantry-zapallo-ombligo');

    await tester.enterText(find.byType(TextField), 'lentejas');
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.image_not_supported_outlined), findsOneWidget);

    await tester.enterText(find.byType(TextField), '');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Proteínas'));
    await tester.pumpAndSettle();
    expect(find.text('Zapallo macre'), findsNothing);
    await tester.tap(find.widgetWithText(CheckboxListTile, 'Pollo'));
    await tester.pumpAndSettle();
    expect(find.text('1 seleccionado'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'sin coincidencias');
    await tester.pumpAndSettle();
    expect(find.text('No encontramos coincidencias'), findsOneWidget);
    await tester.tap(find.text('Ver marcados (1)'));
    await tester.pumpAndSettle();
    expect(find.text('Pollo'), findsOneWidget);
    expect(find.text('Lentejas'), findsNothing);
    expect(find.text('Arroz blanco corriente'), findsNothing);

    await tester.tap(find.text('Guardar y actualizar mi plan'));
    expect(repo.saved?.foodIds, {'chicken'});
    repo.pending.complete(const Fallo(DatosInvalidos('No se guardó.')));
    await tester.pumpAndSettle();
    expect(find.text('No se guardó.'), findsOneWidget);
    expect(find.text('1 seleccionado'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  test(
    'search keeps all 1126 foods and combines accents, groups and selection',
    () {
      final foods =
          List.generate(
              1124,
              (i) => PantryFood(id: '$i', name: 'Alimento $i', group: 'Otros'),
            )
            ..add(
              const PantryFood(
                id: 'p',
                name: 'Plátano de la isla',
                group: 'Frutas',
              ),
            )
            ..add(
              const PantryFood(
                id: 'f',
                name: 'Frejol negro',
                group: 'Legumbres',
              ),
            );
      expect(PantrySearchResult(foods, '', '', null).foods, hasLength(1126));
      expect(
        PantrySearchResult(
          foods,
          'platano isla',
          'Frutas',
          'p',
        ).foods.single.id,
        'p',
      );
      expect(
        PantrySearchResult(foods, 'frijol', '', null).foods.single.id,
        'f',
      );
      expect(
        PantrySearchResult(foods, 'platano', 'Otros', null).foods,
        isEmpty,
      );
      expect(PantrySearchResult(foods, '', '', '').foods, isEmpty);
      expect(
        PantrySearchResult(foods, '1123', '', null).foods.single.id,
        '1123',
      );
    },
  );

  test('catalog alternates dish types without losing recipes', () {
    Recipe recipe(String id, String name) => Recipe(
      id: id,
      name: name,
      kcal: 1,
      protein: 1,
      carbs: 1,
      fat: 1,
      minutes: 1,
      instructions: [],
      mealTypes: [],
    );
    final rows = [
      recipe('1', 'Avena con fresa'),
      recipe('2', 'Avena con mango'),
      recipe('3', 'Bowl con pollo'),
      recipe('4', 'Tortilla de verduras'),
    ];
    final sorted = diversifyRecipes(rows);
    expect(sorted.map((r) => r.id), ['1', '3', '4', '2']);
    expect(sorted.toSet(), rows.toSet());
  });

  testWidgets('picker reaches food beyond row 1000 and supports large text', (
    tester,
  ) async {
    final foods = List.generate(
      1125,
      (i) => <String, dynamic>{
        'id': '$i',
        'name': 'Alimento $i',
        'food_group': 'Cereales',
      },
    );
    final selected = <String>{};
    await tester.pumpWidget(
      ProviderScope(
        overrides: [pantryFoodsProvider.overrideWith((ref) async => foods)],
        child: MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(2)),
            child: child!,
          ),
          home: Scaffold(
            body: SingleChildScrollView(
              child: PantryFoodPicker(
                selectedIds: selected,
                onToggle: (id, value) {
                  if (value) selected.add(id);
                },
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(CheckboxListTile).evaluate().length, lessThan(20));
    await tester.enterText(find.byType(TextField), '1124');
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Alimento 1124'));
    await tester.tap(find.text('Alimento 1124'));
    expect(selected, contains('1124'));
    expect(tester.takeException(), isNull);
  });

  test('save failure retains selected pantry and strict empty selection stays local', () async {
    final repo = _Repository();
    final c = ProviderContainer(
      overrides: [
        identidadSesionProvider.overrideWith((ref) async* {
          yield 'a';
        }),
        nutritionExtrasRepositoryProvider.overrideWithValue(repo),
      ],
    );
    addTearDown(c.dispose);
    final sub = c.listen(pantryControllerProvider, (_, _) {});
    addTearDown(sub.close);
    await c.read(pantryControllerProvider.future);
    final ctrl = c.read(pantryControllerProvider.notifier);
    ctrl.strict(true);
    expect(await ctrl.save(), false);
    expect(repo.saved, isNull);
    ctrl.toggle('rice', true);
    final save = ctrl.save();
    repo.pending.complete(const Fallo(DatosInvalidos('Incompatible')));
    expect(await save, false);
    expect(c.read(pantryControllerProvider).value!.selection.foodIds, {'rice'});
    expect(c.read(pantryControllerProvider).value!.error, 'Incompatible');
  });

  test(
    'saving during account change cannot publish former user state',
    () async {
      final session = StreamController<String?>.broadcast();
      final repo = _Repository();
      final c = ProviderContainer(
        overrides: [
          identidadSesionProvider.overrideWith((ref) async* {
            yield 'a';
            yield* session.stream;
          }),
          nutritionExtrasRepositoryProvider.overrideWithValue(repo),
        ],
      );
      addTearDown(() async {
        c.dispose();
        await session.close();
      });
      final sub = c.listen(pantryControllerProvider, (_, _) {});
      addTearDown(sub.close);
      await c.read(pantryControllerProvider.future);
      final ctrl = c.read(pantryControllerProvider.notifier);
      ctrl.toggle('rice', true);
      final saving = ctrl.save();
      session.add('b');
      await c.pump();
      await Future<void>.delayed(Duration.zero);
      await c.pump();
      repo.pending.complete(Result.ok());
      expect(await saving, false);
      await c.read(pantryControllerProvider.future);
      expect(
        c.read(pantryControllerProvider).value!.selection.foodIds,
        isEmpty,
      );
    },
  );
}
