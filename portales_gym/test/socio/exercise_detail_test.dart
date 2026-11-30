import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:portales_gym/core/errors/failure.dart';
import 'package:portales_gym/core/errors/result.dart';
import 'package:portales_gym/core/models/training.dart';
import 'package:portales_gym/data/providers.dart';
import 'package:portales_gym/design_system/design_system.dart';
import 'package:portales_gym/socio/features/training/exercise_detail_screen.dart';
import 'package:portales_gym/socio/features/training/workout_screen.dart';
import 'package:portales_gym/socio/features/training/exercise_reference_screen.dart';
import 'package:portales_gym/socio/features/training/training_providers.dart';

import '../support/layout_previews.dart';
import '../support/preview_repositories.dart';

const _items = [
  TrainingItem(
    id: 'a',
    exerciseId: 'a',
    name: 'Ejercicio A',
    sets: 3,
    reps: 12,
    restSeconds: 90,
    instructions: 'Movimiento controlado.',
  ),
  TrainingItem(
    id: 'b',
    exerciseId: 'b',
    name: 'Ejercicio B',
    sets: 3,
    reps: 10,
    restSeconds: 90,
    instructions: 'Movimiento controlado.',
  ),
];

class _Repository extends PreviewTrainingRepository {
  bool failLoad = false;
  int saves = 0;
  @override
  Future<Result<WorkoutLog?>> loadWorkout(String dayId) async =>
      failLoad ? const Fallo(NoSePudoGuardar()) : Exito(workout);
  @override
  Future<Result<void>> saveWorkout(WorkoutLog value) async {
    saves++;
    return super.saveWorkout(value);
  }
}

Future<GoRouter> _mount(
  WidgetTester tester,
  _Repository repository, {
  double scale = 1,
  List<TrainingItem> items = _items,
}) async {
  tester.view.physicalSize = const Size(320, 740);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final router = GoRouter(
    initialLocation: '/a',
    routes: [
      GoRoute(
        path: '/ejercicios/:id',
        builder: (_, state) =>
            ExerciseReferenceScreen(exerciseId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/sesion',
        builder: (_, _) => const WorkoutScreen(dayId: 'day'),
      ),
      for (final id in ['a', 'b'])
        GoRoute(
          path: '/$id',
          builder: (_, _) => RepaintBoundary(
            key: const ValueKey('preview'),
            child: ExerciseDetailScreen(dayId: 'day', exerciseId: id),
          ),
        ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        identidadSesionProvider.overrideWith((_) => Stream.value('member')),
        trainingRepositoryProvider.overrideWithValue(repository),
        workoutSyncProvider.overrideWith((_) {}),
        routineProvider.overrideWith(
          (_) async => TrainingRoutine(
            id: 'routine',
            title: 'Rutina',
            source: 'coach',
            days: [
              TrainingDay(
                id: 'day',
                name: 'Tren superior',
                index: 1,
                items: items,
              ),
            ],
          ),
        ),
      ],
      child: MaterialApp.router(theme: TemaSocio.oscuro, routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
  return router;
}

Future<void> _saveSet(WidgetTester tester) async {
  final button = find.widgetWithText(FilledButton, 'Guardar serie');
  await tester.scrollUntilVisible(
    button,
    220,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.ensureVisible(button);
  await tester.pumpAndSettle();
  await tester.tap(button);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadPreviewFonts);
  testWidgets(
    'propuesta remota muestra carga pendiente y abre la ficha compatible',
    (tester) async {
      await _mount(
        tester,
        _Repository(),
        items: const [
          TrainingItem(
            id: 'a',
            exerciseId: 'a',
            name: 'Curl martillo',
            sets: 2,
            reps: 12,
            restSeconds: 90,
            instructions: 'Movimiento controlado.',
            equipment: 'mancuerna',
            libraryId: 'hammer-curl',
            notes: 'Vuelta progresiva. Ajusta la carga con el entrenador.',
          ),
        ],
      );
      expect(find.text('Carga por ajustar'), findsOneWidget);
      final link = find.text('Ver guía del ejercicio');
      await tester.scrollUntilVisible(
        link,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(link);
      await tester.pumpAndSettle();
      expect(
        find.text('Vuelta progresiva. Ajusta la carga con el entrenador.'),
        findsOneWidget,
      );
      await tester.tap(link);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<ExerciseReferenceScreen>(
              find.byType(ExerciseReferenceScreen),
            )
            .exerciseId,
        'hammer-curl',
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
  testWidgets(
    'detalle y sesión comparten series y guardan el esfuerzo elegido',
    (tester) async {
      final repository = _Repository();
      final router = await _mount(tester, repository);
      // Cada pantalla tiene su propia clave para el mismo campo.
      Future<void> effort(String key, String value) async {
        final field = find.byKey(ValueKey(key));
        await tester.scrollUntilVisible(
          field,
          220,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.ensureVisible(field);
        await tester.pumpAndSettle();
        await tester.tap(field);
        await tester.pumpAndSettle();
        await tester.tap(
          find.descendant(
            of: find.byType(DropdownMenuItem<String>),
            matching: find.text(value),
          ),
        );
        await tester.pumpAndSettle();
      }

      await effort('exercise-set-effort', 'Al límite');
      await _saveSet(tester);
      final id = repository.workout!.id;
      unawaited(router.push<void>('/sesion'));
      await tester.pumpAndSettle();
      await effort('workout-set-effort', 'Fácil');
      await _saveSet(tester);
      expect(repository.workout!.id, id);
      expect(repository.workout!.sets.map((s) => s['set_number']), [1, 2]);
      expect(repository.workout!.sets.map((s) => s['reps']), [12, 12]);
      expect(repository.workout!.sets.map((s) => s['rpe']), [
        'Al límite',
        'Fácil',
      ]);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
  testWidgets('una sesión terminada antes permite comenzar otra', (
    tester,
  ) async {
    final repository = _Repository()
      ..workout = WorkoutLog(
        id: 'semana-pasada',
        dayId: 'day',
        startedAt: DateTime.utc(2026, 11, 20),
        finishedAt: DateTime.utc(2026, 11, 20, 1),
        sets: const [],
      );
    await _mount(tester, repository);
    final start = find.text('Comenzar otra sesión');
    await tester.scrollUntilVisible(
      start,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(start);
    await tester.pumpAndSettle();
    expect(repository.workout!.id, isNot('semana-pasada'));
    expect(repository.workout!.finishedAt, isNull);
    await tester.scrollUntilVisible(
      find.text('Guardar serie'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Guardar serie'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets(
    'load failure blocks writes; retry restores the existing session',
    (tester) async {
      final repository = _Repository()..failLoad = true;
      repository.workout = WorkoutLog(
        id: 'existing',
        dayId: 'day',
        startedAt: DateTime.utc(2026),
        sets: [
          {'exercise_id': 'b', 'set_number': 1},
        ],
      );
      await _mount(tester, repository);
      expect(find.text('Guardar serie'), findsNothing);
      final retry = find.text('Reintentar');
      await tester.scrollUntilVisible(
        retry,
        220,
        scrollable: find.byType(Scrollable).first,
      );
      repository.failLoad = false;
      await tester.tap(retry);
      await tester.pumpAndSettle();
      await _saveSet(tester);
      expect(repository.saves, 1);
      expect(repository.workout!.id, 'existing');
      expect(repository.workout!.sets.length, 2);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'A to B to A appends to one session without losing either exercise',
    (tester) async {
      final repository = _Repository();
      final router = await _mount(tester, repository);
      await _saveSet(tester);
      final id = repository.workout!.id;
      unawaited(router.push<void>('/b'));
      await tester.pumpAndSettle();
      await _saveSet(tester);
      router.pop();
      await tester.pumpAndSettle();
      await _saveSet(tester);
      expect(repository.workout!.id, id);
      expect(repository.workout!.sets.map((s) => s['exercise_id']), [
        'a',
        'b',
        'a',
      ]);
      expect(repository.workout!.sets.map((s) => s['set_number']), [1, 1, 2]);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('failed reread cannot overwrite a session', (tester) async {
    final repository = _Repository();
    await _mount(tester, repository);
    repository.failLoad = true;
    await _saveSet(tester);
    expect(repository.saves, 0);
    expect(find.text('Guardar serie'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a session finished elsewhere remains finished', (tester) async {
    final repository = _Repository();
    await _mount(tester, repository);
    repository.workout = WorkoutLog(
      id: 'finished',
      dayId: 'day',
      startedAt: DateTime.utc(2026),
      finishedAt: DateTime.utc(2026, 1, 1, 1),
    );
    await _saveSet(tester);
    expect(repository.saves, 0);
    expect(repository.workout!.finishedAt, isNotNull);
    expect(find.text('Guardar serie'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets('real machine exercise at 320px and scale $scale', (
      tester,
    ) async {
      await _mount(
        tester,
        _Repository(),
        scale: scale,
        items: const [
          TrainingItem(
            id: 'a',
            exerciseId: 'a',
            name: 'Press de hombros en máquina',
            sets: 3,
            reps: 10,
            restSeconds: 90,
            instructions: '',
          ),
        ],
      );
      await tester.runAsync(
        () => precacheImage(
          const ResizeImage(
            AssetImage('assets/images/machines/PORTALES-003-photo.webp'),
            width: 720,
          ),
          tester.element(find.byType(ExerciseDetailScreen)),
        ),
      );
      await tester.pumpAndSettle();
      await captureLayoutPreview(tester, 'ejercicio-portales-$scale');
      final button = find.widgetWithText(FilledButton, 'Guardar serie');
      await tester.scrollUntilVisible(
        button,
        220,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
}
