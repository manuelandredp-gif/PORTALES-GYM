import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/core/models/training.dart';
import 'package:portales_gym/data/providers.dart';
import 'package:portales_gym/design_system/theme/tema_socio.dart';
import 'package:portales_gym/socio/features/training/training_providers.dart';
import 'package:portales_gym/socio/features/training/workout_screen.dart';

import '../support/preview_repositories.dart';

void main() {
  testWidgets(
    'switching account discards editable sets and starts a separate session',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final identities = StreamController<String?>.broadcast();
      addTearDown(identities.close);
      final repo = PreviewTrainingRepository()
        ..workout = WorkoutLog(
          id: 'private-session-a',
          dayId: 'day-preview',
          startedAt: DateTime.utc(2026),
          sets: [
            {
              'id': 'set-a',
              'exercise_id': 'exercise-preview',
              'set_number': 1,
              'weight_kg': 20,
              'reps': 10,
            },
          ],
        );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            identidadSesionProvider.overrideWith((_) => identities.stream),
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
      identities.add('member-a');
      await tester.pumpAndSettle();
      expect(find.text('1 serie registrada'), findsOneWidget);
      repo.workout = null;
      identities.add('member-b');
      await tester.pumpAndSettle();
      expect(find.text('1 serie registrada'), findsNothing);
      await tester.scrollUntilVisible(
        find.text('Guardar serie'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Guardar serie'));
      await tester.pumpAndSettle();
      expect(repo.workout!.id, isNot('private-session-a'));
      expect(repo.workout!.sets, hasLength(1));
      expect(repo.workout!.sets.single['weight_kg'], 0);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
