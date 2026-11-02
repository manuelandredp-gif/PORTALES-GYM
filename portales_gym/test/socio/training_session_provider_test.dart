import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/core/errors/failure.dart';
import 'package:portales_gym/core/errors/result.dart';
import 'package:portales_gym/core/models/training.dart';
import 'package:portales_gym/data/providers.dart';
import 'package:portales_gym/design_system/theme/tema_socio.dart';
import 'package:portales_gym/socio/features/training/training_providers.dart';
import 'package:portales_gym/socio/features/training/training_error_state.dart';

import '../support/preview_repositories.dart';

class _Training extends PreviewTrainingRepository {
  var calls = 0;
  String owner = 'member-a';
  bool denied = false;
  @override
  Future<Result<TrainingRoutine?>> loadRoutine() async {
    calls++;
    return denied
        ? const Fallo(SinConexion())
        : Exito(
            TrainingRoutine(
              id: owner,
              title: owner,
              source: 'test',
              days: const [],
            ),
          );
  }
}

void main() {
  test(
    'routine is reloaded on account identity change without requiring logout',
    () async {
      final ids = StreamController<String?>.broadcast(sync: true);
      final repo = _Training();
      final container = ProviderContainer(
        overrides: [
          identidadSesionProvider.overrideWith((_) => ids.stream),
          trainingRepositoryProvider.overrideWithValue(repo),
        ],
      );
      addTearDown(container.dispose);
      addTearDown(ids.close);
      container.listen(routineProvider, (_, _) {});
      ids.add('member-a');
      expect((await container.read(routineProvider.future))!.id, 'member-a');
      repo.owner = 'member-b';
      ids.add('member-b');
      await Future<void>.delayed(Duration.zero);
      expect((await container.read(routineProvider.future))!.id, 'member-b');
      expect(repo.calls, 2);
    },
  );

  testWidgets(
    'failed routine does not retry in the background; explicit retry still works',
    (tester) async {
      final repo = _Training()..denied = true;
      final container = ProviderContainer(
        overrides: [
          identidadSesionProvider.overrideWith((_) => Stream.value('member-a')),
          trainingRepositoryProvider.overrideWithValue(repo),
        ],
      );
      addTearDown(container.dispose);
      container.listen(routineProvider, (_, _) {});
      await expectLater(
        container.read(routineProvider.future),
        throwsA(isA<SinConexion>()),
      );
      await tester.pump(const Duration(seconds: 30));
      expect(repo.calls, 1);
      repo.denied = false;
      container.invalidate(routineProvider);
      expect((await container.read(routineProvider.future))!.id, 'member-a');
      expect(repo.calls, 2);
      container.dispose();
      await tester.pump();
    },
  );

  testWidgets(
    'permission failure is readable at 200 percent and is not labelled offline',
    (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      var retries = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: TemaSocio.oscuro,
          home: Scaffold(
            body: TrainingErrorState(
              error: const SesionNecesaria(),
              onRetry: () => retries++,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Inicia sesión para continuar.'), findsOneWidget);
      expect(find.text('Sin conexión'), findsNothing);
      await tester.scrollUntilVisible(
        find.text('Reintentar'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Reintentar'));
      expect(retries, 1);
      expect(tester.takeException(), isNull);
    },
  );
}
