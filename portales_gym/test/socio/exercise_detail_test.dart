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
import 'package:portales_gym/socio/features/training/training_providers.dart';

import '../support/layout_previews.dart';
import '../support/preview_repositories.dart';

const _items = [
  TrainingItem(
    id: 'a',
    exerciseId: 'a',
    name: 'Ejercicio A',
    sets: 3,
    reps: 10,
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
