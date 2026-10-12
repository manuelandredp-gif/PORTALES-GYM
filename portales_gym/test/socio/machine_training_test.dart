import 'package:flutter/material.dart';
import 'package:portales_gym/design_system/design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:portales_gym/core/errors/failure.dart';
import 'package:portales_gym/routing/member_redirect.dart';
import 'package:portales_gym/socio/features/machines/machine_training_screen.dart';

void main() {
  test('la ficha de máquina es pública pero registrar requiere sesión', () {
    for (final path in ['/m/GYM-001', '/m/GYM-001/entrenar']) {
      expect(
        memberRedirect(
          path: path,
          connected: true,
          signedIn: false,
          member: null,
          today: DateTime(2026, 10, 12),
        ),
        path.endsWith('/entrenar') ? '/login' : null,
      );
    }
  });
  testWidgets('ejercicio vinculado abre su día con selección de ejercicio', (
    tester,
  ) async {
    final router = GoRouter(
      initialLocation: '/m/GYM-001/entrenar',
      routes: [
        GoRoute(
          path: '/m/:code/entrenar',
          builder: (_, _) => const MachineTrainingScreen(code: 'GYM-001'),
        ),
        GoRoute(
          path: '/rutinas/sesion/:id',
          builder: (_, s) => Text(
            '${s.pathParameters['id']} / ${s.uri.queryParameters['ejercicio']}',
          ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          machineTargetsProvider.overrideWith(
            (ref, code) async => [
              {
                'day_id': 'day-a',
                'day_name': 'Piernas',
                'exercise_id': 'exercise-a',
                'name': 'Prensa',
              },
            ],
          ),
        ],
        child: MaterialApp.router(
          theme: TemaSocio.oscuro,
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Prensa'));
    await tester.pumpAndSettle();
    expect(find.text('day-a / exercise-a'), findsOneWidget);
  });
  testWidgets('sin conexión ofrece rutina guardada, sin inventar ejercicios', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          machineTargetsProvider.overrideWith(
            (ref, code) async => throw const SinConexion(),
          ),
        ],
        child: MaterialApp(
          theme: TemaSocio.oscuro,
          home: const MachineTrainingScreen(code: 'GYM-001'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Abrir mi rutina guardada'), findsOneWidget);
    expect(find.text('Reintentar'), findsOneWidget);
    expect(find.byType(Card), findsNothing);
  });
}
