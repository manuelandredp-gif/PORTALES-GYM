import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/core/errors/failure.dart';
import 'package:portales_gym/core/errors/result.dart';
import 'package:portales_gym/data/providers.dart';
import 'package:portales_gym/design_system/design_system.dart';
import 'package:go_router/go_router.dart';
import 'package:portales_gym/socio/features/auth/presentation/login_screen.dart';

import '../../../support/fake_auth_repository.dart';

Widget _app(FakeAuthRepository fake) => ProviderScope(
  overrides: [authRepositoryProvider.overrideWithValue(fake)],
  child: MaterialApp.router(
    theme: TemaSocio.oscuro,
    routerConfig: GoRouter(
      initialLocation: '/login',
      routes: [
        GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
        GoRoute(
          path: '/inicio',
          builder: (_, _) => const Scaffold(body: Text('Inicio autorizado')),
        ),
      ],
    ),
  ),
);

void main() {
  testWidgets('muestra errores de validación si los campos están vacíos', (
    tester,
  ) async {
    final fake = FakeAuthRepository();
    addTearDown(fake.dispose);
    await tester.pumpWidget(_app(fake));

    await tester.tap(find.widgetWithText(FilledButton, 'Entrar'));
    await tester.pump();

    expect(find.text('Escribe tu correo.'), findsOneWidget);
    expect(find.text('Escribe tu contraseña.'), findsOneWidget);
    expect(fake.llamadasIniciarSesion, 0);
  });

  testWidgets('login correcto navega al inicio', (tester) async {
    final fake = FakeAuthRepository();
    addTearDown(fake.dispose);
    await tester.pumpWidget(_app(fake));

    await tester.enterText(
      find.byType(TextFormField).at(0),
      'diego@portales.test',
    );
    await tester.enterText(find.byType(TextFormField).at(1), '12345678');
    await tester.tap(find.widgetWithText(FilledButton, 'Entrar'));
    await tester.pumpAndSettle();

    expect(fake.llamadasIniciarSesion, 1);
    expect(find.text('Inicio autorizado'), findsOneWidget);
  });

  testWidgets('login fallido muestra el mensaje de error', (tester) async {
    final fake = FakeAuthRepository(
      siguienteResultado: const Fallo<void>(CredencialesInvalidas()),
    );
    addTearDown(fake.dispose);
    await tester.pumpWidget(_app(fake));

    await tester.enterText(
      find.byType(TextFormField).at(0),
      'diego@portales.test',
    );
    await tester.enterText(find.byType(TextFormField).at(1), 'claveMala');
    await tester.tap(find.widgetWithText(FilledButton, 'Entrar'));
    await tester.pumpAndSettle();

    expect(find.text('Correo o contraseña incorrectos.'), findsOneWidget);
  });
}
