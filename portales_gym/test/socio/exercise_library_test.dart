import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:portales_gym/design_system/design_system.dart';
import 'package:portales_gym/shared/privacy/privacy_screen.dart';
import 'package:portales_gym/socio/features/training/exercise_library_screen.dart';
import 'package:portales_gym/socio/features/training/exercise_reference_screen.dart';

import '../support/layout_previews.dart';

Future<GoRouter> mount(
  WidgetTester tester, {
  double scale = 1,
  String path = '/ejercicios',
  Future<bool> Function(Uri)? opener,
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
    final router = await mount(tester);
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
    await mount(tester);
    await tester.tap(find.text('Core'));
    await tester.enterText(find.byType(TextField), 'inexistente');
    await tester.pumpAndSettle();
    final clear = find.text('Limpiar filtros');
    await tester.ensureVisible(clear);
    await tester.tap(clear);
    await tester.pumpAndSettle();
    expect(find.text('26 de 26 ejercicios'), findsOneWidget);
  });

  for (final path in ['/ejercicios', '/ejercicios/dumbbell-curl']) {
    testWidgets('texto 200 % accesible en $path', (tester) async {
      await mount(tester, scale: 2, path: path);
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
    await mount(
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
    await mount(tester, path: '/ejercicios/desconocido');
    expect(find.text('Ejercicio no encontrado.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
