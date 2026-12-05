import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/core/models/workout_sync.dart';
import 'package:portales_gym/socio/features/training/training_providers.dart';
import 'package:portales_gym/socio/features/training/workout_sync_indicator.dart';

import '../support/preview_repositories.dart';

class _Training extends PreviewTrainingRepository {
  final changes = StreamController<List<PendingWorkoutSync>>();
  int manualRetries = 0;

  @override
  Stream<List<PendingWorkoutSync>> watchPendingWorkouts() => changes.stream;

  @override
  Future<void> synchronize({bool retryRejected = false}) async {
    if (!retryRejected) return;
    manualRetries++;
    changes.add(const []);
  }
}

void main() {
  testWidgets('explica el rechazo y actualiza el estado al reintentar', (
    tester,
  ) async {
    final repository = _Training();
    addTearDown(repository.changes.close);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [trainingRepositoryProvider.overrideWithValue(repository)],
        child: const MaterialApp(home: Scaffold(body: WorkoutSyncIndicator())),
      ),
    );
    repository.changes.add(const [
      PendingWorkoutSync(id: 'workout-1', issue: WorkoutSyncIssue.membership),
    ]);
    await tester.pumpAndSettle();
    await tester.tap(find.text('1 sesión sin sincronizar'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Tu membresía no está vigente'), findsOneWidget);
    expect(
      find.text('Los envíos siguen guardados en este dispositivo.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Reintentar sincronización'));
    await tester.pumpAndSettle();

    expect(repository.manualRetries, 1);
    expect(find.text('Todo sincronizado.'), findsOneWidget);
  });

  testWidgets('explica el conflicto de cierre y conserva el aviso', (
    tester,
  ) async {
    final repository = _Training();
    addTearDown(repository.changes.close);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [trainingRepositoryProvider.overrideWithValue(repository)],
        child: const MaterialApp(home: Scaffold(body: WorkoutSyncIndicator())),
      ),
    );
    repository.changes.add(const [
      PendingWorkoutSync(id: 'workout-1', issue: WorkoutSyncIssue.closed),
    ]);
    await tester.pumpAndSettle();
    await tester.tap(find.text('1 sesión sin sincronizar'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('El servidor ya registró el cierre'),
      findsOneWidget,
    );
    expect(find.text('Reintentar sincronización'), findsNothing);
    expect(find.text('Todo sincronizado.'), findsNothing);
  });
}
