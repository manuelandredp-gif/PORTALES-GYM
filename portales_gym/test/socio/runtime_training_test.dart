import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/core/models/training.dart';
import 'package:portales_gym/core/errors/failure.dart';
import 'package:portales_gym/core/errors/result.dart';
import 'package:portales_gym/data/providers.dart';
import 'package:portales_gym/data/feature_providers.dart';
import 'package:portales_gym/design_system/design_system.dart';
import 'package:portales_gym/socio/features/training/rest_countdown.dart';
import 'package:portales_gym/socio/features/training/training_providers.dart';
import 'package:portales_gym/socio/features/training/workout_screen.dart';
import 'package:portales_gym/data/services/foreground_queue_retry.dart';

import '../support/preview_repositories.dart';

class _Repository extends PreviewTrainingRepository {
  bool fail = false;
  int saves = 0, syncs = 0;
  @override
  Future<Result<WorkoutLog?>> loadWorkout(String id) async =>
      fail ? const Fallo(NoSePudoGuardar()) : Exito(workout);
  @override
  Future<Result<void>> saveWorkout(WorkoutLog value) async {
    saves++;
    return super.saveWorkout(value);
  }

  @override
  Future<void> synchronize({bool retryRejected = false}) async {
    syncs++;
  }
}

void _pause(WidgetTester t) {
  for (final state in [
    AppLifecycleState.inactive,
    AppLifecycleState.hidden,
    AppLifecycleState.paused,
  ]) {
    t.binding.handleAppLifecycleStateChanged(state);
  }
}

void _resume(WidgetTester t) {
  if (t.binding.lifecycleState == AppLifecycleState.paused) {
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
  }
  if (t.binding.lifecycleState == AppLifecycleState.hidden) {
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
  }
  t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
}

void main() {
  for (final alreadyFinished in [false, true]) {
    testWidgets(
      'finishing reads the newest session and respects its completed time: $alreadyFinished',
      (tester) async {
        tester.view.physicalSize = const Size(360, 1200);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final initial = WorkoutLog(
          id: 'same-session',
          dayId: 'day-preview',
          startedAt: DateTime.utc(2026),
          sets: [
            {
              'exercise_id': 'exercise-preview',
              'set_number': 1,
              'weight_kg': 10,
              'reps': 10,
            },
          ],
        );
        final repo = _Repository()..workout = initial;
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              identidadSesionProvider.overrideWith((_) => Stream.value('a')),
              trainingRepositoryProvider.overrideWithValue(repo),
              routineProvider.overrideWith((_) async => previewRoutine),
              workoutSyncProvider.overrideWith((_) {}),
            ],
            child: MaterialApp(
              theme: TemaSocio.oscuro,
              home: const WorkoutScreen(dayId: 'day-preview'),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final latest = initial.add({
          'exercise_id': 'other',
          'set_number': 1,
          'weight_kg': 15,
          'reps': 10,
        });
        repo.workout = alreadyFinished
            ? latest.finish(DateTime.utc(2026, 1, 1, 12))
            : latest;
        await tester.scrollUntilVisible(
          find.text('Terminar sesión'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.text('Terminar sesión'));
        await tester.pumpAndSettle();
        expect(repo.workout!.id, 'same-session');
        expect(repo.workout!.sets, hasLength(2));
        if (alreadyFinished) {
          expect(repo.saves, 0);
          expect(repo.workout!.finishedAt, DateTime.utc(2026, 1, 1, 12));
        } else {
          expect(repo.saves, 1);
          expect(repo.workout!.finishedAt, isNotNull);
        }
        await tester.pumpWidget(const SizedBox());
        expect(tester.takeException(), isNull);
      },
    );
  }
  testWidgets('corrige, borra y abandona series de la sesión en curso', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Map<String, Object?> set(String id, int number) => {
      'id': id,
      'exercise_id': 'exercise-preview',
      'set_number': number,
      'weight_kg': 10,
      'reps': 10,
      'rpe': 'Justo',
      'set_kind': 'work',
    };
    final repo = _Repository()
      ..workout = WorkoutLog(
        id: 'open',
        dayId: 'day-preview',
        startedAt: DateTime.utc(2026),
        sets: [set('a', 1), set('b', 2)],
      );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          identidadSesionProvider.overrideWith((_) => Stream.value('a')),
          trainingRepositoryProvider.overrideWithValue(repo),
          routineProvider.overrideWith((_) async => previewRoutine),
          workoutSyncProvider.overrideWith((_) {}),
        ],
        child: MaterialApp(
          theme: TemaSocio.oscuro,
          home: const WorkoutScreen(dayId: 'day-preview'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    // El peso se precarga con la última serie, no con "0".
    expect(find.text('Última vez: 10 kg × 10'), findsOneWidget);

    Future<void> openMenu(int index) async {
      await tester.scrollUntilVisible(
        find.text('Comprobar sincronización'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      final menu = find.byTooltip('Opciones de la serie').at(index);
      await tester.ensureVisible(menu);
      await tester.tap(menu);
      await tester.pumpAndSettle();
    }

    // La lista muestra la más reciente primero: índice 1 = serie 'a'.
    await openMenu(1);
    await tester.tap(find.text('Corregir'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find
          .descendant(
            of: find.byType(AlertDialog),
            matching: find.byType(TextField),
          )
          .first,
      '12,5',
    );
    await tester.tap(find.text('Guardar cambios'));
    await tester.pumpAndSettle();
    expect(repo.workout!.sets.first['weight_kg'], 12.5);

    await openMenu(1);
    await tester.tap(find.text('Borrar').last);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Borrar'));
    await tester.pumpAndSettle();
    expect(repo.workout!.sets.map((s) => (s['id'], s['set_number'])), [
      ('b', 1),
    ]);

    await tester.ensureVisible(find.text('Abandonar sesión'));
    await tester.tap(find.text('Abandonar sesión'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Se borrarán la serie registrada'),
      findsOneWidget,
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Abandonar'));
    await tester.pumpAndSettle();
    expect(repo.workout, isNull);
  });

  testWidgets(
    'foreground queue retries never overlap and disposal prevents new jobs',
    (tester) async {
      _resume(tester);
      var runs = 0;
      final pending = Completer<void>();
      final retry = ForegroundQueueRetry(() async {
        runs++;
        await pending.future;
      });
      expect(runs, 1);
      await tester.pump(const Duration(seconds: 60));
      expect(runs, 1);
      pending.complete();
      await tester.pump();
      await tester.pump(const Duration(seconds: 30));
      expect(runs, 2);
      retry.dispose();
      await tester.pump(const Duration(seconds: 60));
      expect(runs, 2);
    },
  );
  testWidgets(
    'countdown ticks only its subtree, uses actual duration and stops at expiry',
    (tester) async {
      var now = DateTime.utc(2026), parentBuilds = 0;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [clockProvider.overrideWithValue(Clock(() => now))],
          child: MaterialApp(
            theme: TemaSocio.oscuro,
            home: Scaffold(
              body: Builder(
                builder: (_) {
                  parentBuilds++;
                  return RestCountdown(
                    until: DateTime.utc(2026).add(const Duration(seconds: 90)),
                    durationSeconds: 90,
                  );
                },
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      final baseline = parentBuilds;
      expect(find.text('Descanso: 90 s'), findsOneWidget);
      expect(
        tester
            .widget<CircularProgressIndicator>(
              find.byType(CircularProgressIndicator),
            )
            .value,
        1,
      );
      now = now.add(const Duration(seconds: 30));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Descanso: 60 s'), findsOneWidget);
      expect(parentBuilds, baseline);
      now = now.add(const Duration(seconds: 60));
      await tester.pump(const Duration(seconds: 1));
      expect(find.textContaining('Descanso:'), findsNothing);
      expect(parentBuilds, baseline);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
  testWidgets(
    'hidden/background countdown resumes from deadline without running ticks',
    (tester) async {
      var now = DateTime.utc(2026), visible = true;
      late StateSetter update;
      _resume(tester);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [clockProvider.overrideWithValue(Clock(() => now))],
          child: MaterialApp(
            theme: TemaSocio.oscuro,
            home: Scaffold(
              body: StatefulBuilder(
                builder: (_, set) {
                  update = set;
                  return TickerMode(
                    enabled: visible,
                    child: RestCountdown(
                      until: DateTime.utc(2026)
                          .add(const Duration(seconds: 90)),
                      durationSeconds: 90,
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      );
      update(() => visible = false);
      await tester.pump();
      now = now.add(const Duration(seconds: 20));
      await tester.pump(const Duration(seconds: 3));
      expect(find.text('Descanso: 90 s'), findsOneWidget);
      update(() => visible = true);
      await tester.pump();
      expect(find.text('Descanso: 70 s'), findsOneWidget);
      _pause(tester);
      await tester.pump();
      now = now.add(const Duration(seconds: 80));
      await tester.pump(const Duration(seconds: 3));
      _resume(tester);
      await tester.pump();
      expect(find.textContaining('Descanso:'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
  testWidgets('periodic synchronization pauses in background and is disposed', (
    tester,
  ) async {
    final repo = _Repository();
    final identities = StreamController<String?>();
    addTearDown(identities.close);
    _resume(tester);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          identidadSesionProvider.overrideWith((_) => identities.stream),
          trainingRepositoryProvider.overrideWithValue(repo),
        ],
        child: Consumer(
          builder: (_, ref, _) {
            ref.watch(workoutSyncProvider);
            return const SizedBox();
          },
        ),
      ),
    );
    identities.add('a');
    await tester.pump();
    await tester.pump();
    expect(repo.syncs, 1);
    await tester.pump(const Duration(seconds: 30));
    expect(repo.syncs, 2);
    _pause(tester);
    await tester.pump(const Duration(seconds: 90));
    expect(repo.syncs, 2);
    _resume(tester);
    await tester.pump();
    expect(repo.syncs, 3);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 60));
    expect(repo.syncs, 3);
  });
  testWidgets(
    'failed workout read blocks writes; re-reading before append preserves other sets',
    (tester) async {
      tester.view.physicalSize = const Size(360, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final repo = _Repository()..fail = true;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            identidadSesionProvider.overrideWith((_) => Stream.value('a')),
            trainingRepositoryProvider.overrideWithValue(repo),
            routineProvider.overrideWith((_) async => previewRoutine),
            workoutSyncProvider.overrideWith((_) {}),
          ],
          child: MaterialApp(
            theme: TemaSocio.oscuro,
            home: const WorkoutScreen(dayId: 'day-preview'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Guardar serie'), findsNothing);
      expect(repo.saves, 0);
      repo.fail = false;
      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();
      repo.workout = WorkoutLog(
        id: 'existing',
        dayId: 'day-preview',
        startedAt: DateTime.utc(2026),
        sets: [
          {
            'exercise_id': 'other',
            'set_number': 1,
            'weight_kg': 20,
            'reps': 10,
          },
        ],
      );
      await tester.scrollUntilVisible(
        find.text('Guardar serie'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Guardar serie'));
      await tester.pumpAndSettle();
      expect(repo.workout!.id, 'existing');
      expect(repo.workout!.sets, hasLength(2));
      expect(repo.workout!.sets.first['exercise_id'], 'other');
      await tester.pumpWidget(const SizedBox());
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('guarda el esfuerzo elegido con la serie', (tester) async {
    tester.view.physicalSize = const Size(360, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repo = _Repository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          identidadSesionProvider.overrideWith((_) => Stream.value('a')),
          trainingRepositoryProvider.overrideWithValue(repo),
          routineProvider.overrideWith((_) async => previewRoutine),
          workoutSyncProvider.overrideWith((_) {}),
        ],
        child: MaterialApp(
          theme: TemaSocio.oscuro,
          home: const WorkoutScreen(dayId: 'day-preview'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final effort = find.widgetWithText(
      DropdownButtonFormField<String>,
      'Justo',
    );
    await tester.scrollUntilVisible(
      effort,
      180,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(effort);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Fácil').last);
    await tester.pumpAndSettle();
    final save = find.widgetWithText(FilledButton, 'Guardar serie');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(repo.workout!.sets.single['rpe'], 'Fácil');
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
