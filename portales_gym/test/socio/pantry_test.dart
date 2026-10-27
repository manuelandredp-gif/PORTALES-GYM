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
        ('rice', 'Arroz', 'Cereales'),
        ('oats', 'Avena', 'Cereales'),
        ('chicken', 'Pollo', 'Carnes'),
        ('banana', 'Plátano', 'Frutas'),
        ('lentils', 'Lentejas', 'Legumbres'),
      ])
        <String, dynamic>{'id': id, 'name': name, 'food_group': group},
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
    expect(find.text('Guardar y actualizar mi plan'), findsOneWidget);
    expect(
      tester.getRect(find.text('Guardar y actualizar mi plan')).bottom,
      lessThan(844),
    );
    expect(tester.takeException(), isNull);
    await captureLayoutPreview(tester, 'pantry-mobile');
  });
  test(
    'search keeps all 1125 foods and combines accents, groups and selection',
    () {
      final foods =
          List.generate(
              1125,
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
      expect(PantrySearchResult(foods, '', '', null).foods, hasLength(1127));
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
        PantrySearchResult(foods, '1124', '', null).foods.single.id,
        '1124',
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
