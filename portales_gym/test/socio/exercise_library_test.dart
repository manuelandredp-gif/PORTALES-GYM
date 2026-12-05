import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:portales_gym/core/errors/result.dart';
import 'package:portales_gym/core/models/training.dart';
import 'package:portales_gym/core/models/training_catalog_exercise.dart';
import 'package:portales_gym/core/repositories/training_repository.dart';
import 'package:portales_gym/design_system/design_system.dart';
import 'package:portales_gym/shared/privacy/privacy_screen.dart';
import 'package:portales_gym/socio/features/training/exercise_library_screen.dart';
import 'package:portales_gym/socio/features/training/exercise_reference_screen.dart';
import 'package:portales_gym/socio/features/training/training_catalog_provider.dart';
import 'package:portales_gym/socio/features/training/training_providers.dart';

import '../support/layout_previews.dart';

class _Catalog implements TrainingCatalogRepository {
  static const exercise = TrainingCatalogExercise(
    id: 'actual-exercise',
    name: 'Remo técnico Portales',
    zone: 'espalda',
    equipment: 'cable',
    primaryMuscles: ['Dorsal ancho'],
    instructions: 'Controla la vuelta a la posición inicial.',
    skill: 2,
    canAdd: true,
  );
  (String, String)? append;

  TrainingRoutine get routine => TrainingRoutine(
    id: 'active',
    title: 'Personalizada',
    source: 'plantilla',
    days: [
      TrainingDay(
        id: 'pull-day',
        name: 'Tirón',
        index: 1,
        items: [
          if (append != null)
            const TrainingItem(
              id: 'item',
              exerciseId: 'actual-exercise',
              name: 'Remo técnico Portales',
              sets: 3,
              reps: 10,
              restSeconds: 90,
              instructions: '',
            ),
        ],
      ),
    ],
  );

  @override
  Future<Result<List<TrainingCatalogExercise>>> loadExerciseCatalog() async =>
      const Exito([exercise]);

  @override
  Future<Result<void>> addRoutineExercise({
    required String dayId,
    required String exerciseId,
  }) async {
    append = (dayId, exerciseId);
    return Result.ok();
  }
}

Future<GoRouter> _mount(
  WidgetTester tester, {
  double scale = 1,
  String path = '/ejercicios',
  Future<bool> Function(Uri)? opener,
  _Catalog? catalog,
}) async {
  tester.view.physicalSize = const Size(320, 740);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final router = GoRouter(
    initialLocation: path,
    routes: [
      GoRoute(
        path: '/ejercicios',
        builder: (_, _) => const ExerciseLibraryScreen(),
      ),
      GoRoute(
        path: '/ejercicios/:id',
        builder: (_, state) =>
            ExerciseReferenceScreen(exerciseId: state.pathParameters['id']!),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        if (catalog != null) ...[
          trainingCatalogRepositoryProvider.overrideWithValue(catalog),
          routineProvider.overrideWith((_) async => catalog.routine),
        ],
        externalDocumentOpenerProvider.overrideWithValue(
          opener ?? (_) async => false,
        ),
      ],
      child: MaterialApp.router(
        theme: TemaSocio.oscuro,
        routerConfig: router,
        builder: (_, child) =>
            RepaintBoundary(key: const ValueKey('preview'), child: child!),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return router;
}

void main() {
  setUpAll(loadPreviewFonts);

  testWidgets('búsqueda, ficha y regreso conservan filtros; no inventa video', (
    tester,
  ) async {
    final router = await _mount(tester);
    await captureLayoutPreview(tester, 'biblioteca-inicial-320');
    await tester.enterText(find.byType(TextField), 'incline bench');
    await tester.pumpAndSettle();
    expect(find.text('1 de 26 ejercicios'), findsOneWidget);
    await tester.tap(find.text('Press inclinado con barra'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<ExerciseReferenceScreen>(find.byType(ExerciseReferenceScreen))
          .exerciseId,
      'incline-bench-press',
    );
    expect(find.text('Músculos que trabaja'), findsOneWidget);
    await captureLayoutPreview(tester, 'ficha-inicial-320');
    await tester.scrollUntilVisible(
      find.text('Demostración pendiente'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Demostración pendiente'), findsOneWidget);
    router.pop();
    await tester.pumpAndSettle();
    expect(find.text('incline bench'), findsOneWidget);
    expect(find.text('1 de 26 ejercicios'), findsOneWidget);
    await captureLayoutPreview(tester, 'biblioteca-320');
    expect(tester.takeException(), isNull);
  });

  testWidgets('sin resultados permite limpiar búsqueda y zona', (tester) async {
    await _mount(tester);
    await tester.tap(find.text('Core'));
    await tester.enterText(find.byType(TextField), 'inexistente');
    await tester.pumpAndSettle();
    final clear = find.text('Limpiar filtros');
    await tester.ensureVisible(clear);
    await tester.tap(clear);
    await tester.pumpAndSettle();
    expect(find.text('Press de banca con barra'), findsOneWidget);
  });

  testWidgets('combina filtros y agrega el ejercicio real al día elegido', (
    tester,
  ) async {
    final catalog = _Catalog();
    await _mount(tester, catalog: catalog);
    await tester.enterText(find.byType(TextField), 'Remo técnico');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Equipo: Todos'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Polea'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nivel: Todos'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Intermedio'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(_Catalog.exercise.name));
    await tester.pumpAndSettle();
    final add = find.text('Agregar a mi rutina');
    await tester.ensureVisible(add);
    await tester.tap(add);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tirón'));
    await tester.pumpAndSettle();
    expect(catalog.append, ('pull-day', _Catalog.exercise.id));
    expect(find.text('Ejercicio agregado a Tirón.'), findsOneWidget);
    expect(find.text('Ver en Tirón · Día 1'), findsOneWidget);
  });

  for (final path in ['/ejercicios', '/ejercicios/dumbbell-curl']) {
    testWidgets('texto 200 % accesible en $path', (tester) async {
      await _mount(tester, scale: 2, path: path);
      await captureLayoutPreview(
        tester,
        path == '/ejercicios'
            ? 'biblioteca-320-texto200'
            : 'ficha-320-texto200',
      );
      final scroll = find.byType(Scrollable).first;
      for (var i = 0; i < 5; i++) {
        await tester.drag(scroll, const Offset(0, -400));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
    });
  }

  testWidgets('abre la fuente correcta y conserva guía si falla el navegador', (
    tester,
  ) async {
    Uri? opened;
    await _mount(
      tester,
      path: '/ejercicios/plank',
      opener: (uri) async {
        opened = uri;
        throw StateError('navegador no disponible');
      },
    );
    final button = find.text('Fuente técnica · StrengthLog (inglés)');
    await tester.scrollUntilVisible(
      button,
      400,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(opened.toString(), 'https://www.strengthlog.com/plank/');
    expect(
      find.text(
        'No se pudo abrir la fuente. La guía sigue disponible sin conexión.',
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('enlace desconocido es recuperable', (tester) async {
    await _mount(tester, path: '/ejercicios/desconocido');
    expect(find.text('Ejercicio no encontrado.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
