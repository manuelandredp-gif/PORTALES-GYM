import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/data/providers.dart';
import 'package:portales_gym/data/supabase/supabase_init.dart';
import 'package:portales_gym/design_system/design_system.dart';
import 'package:portales_gym/socio/socio_app.dart';

import '../support/fake_auth_repository.dart';

/// Monta la app reemplazando la conexión real por un resultado fijo (sin red).
Widget _app(Future<EstadoConexion> Function() conexion) => ProviderScope(
  overrides: [
    estadoConexionProvider.overrideWith((ref) => conexion()),
    authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
  ],
  child: const SocioApp(),
);

void main() {
  testWidgets(
    'se dibuja de inmediato y muestra "Preparando tu sesión…" mientras verifica',
    (tester) async {
      final pendiente = Completer<EstadoConexion>();
      await tester.pumpWidget(_app(() => pendiente.future));

      expect(find.bySemanticsLabel('Portales Gym'), findsOneWidget);
      expect(find.text('Preparando tu sesión…'), findsOneWidget);
      final entrar = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Entrar'),
      );
      expect(entrar.onPressed, isNull);

      pendiente.complete(EstadoConexion.conectado);
      await tester.pump();
      expect(find.text('Listo para entrar'), findsOneWidget);
    },
  );

  testWidgets(
    'avisa que falta configurar Supabase y deja "Entrar" desactivado',
    (tester) async {
      await tester.pumpWidget(_app(() async => EstadoConexion.sinConfigurar));
      await tester.pump();

      expect(
        find.text('Tu gimnasio aún no ha habilitado el acceso.'),
        findsOneWidget,
      );
      final entrar = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Entrar'),
      );
      expect(entrar.onPressed, isNull);
    },
  );

  testWidgets('con conexión activa "Entrar"', (tester) async {
    await tester.pumpWidget(_app(() async => EstadoConexion.conectado));
    await tester.pump();

    final entrar = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Entrar'),
    );
    expect(entrar.onPressed, isNotNull);
  });

  testWidgets('avisa cuando Supabase no responde', (tester) async {
    await tester.pumpWidget(_app(() async => EstadoConexion.sinRespuesta));
    await tester.pump();

    expect(
      find.text('Sin conexión: puedes consultar tus planes guardados.'),
      findsOneWidget,
    );
  });

  testWidgets('usa la identidad móvil y letras incluidas sin descargarlas', (
    tester,
  ) async {
    await tester.pumpWidget(_app(() async => EstadoConexion.conectado));
    await tester.pump();

    final tema = Theme.of(tester.element(find.text('Tu gimnasio contigo')));
    expect(tema.brightness, Brightness.dark);
    expect(tema.colorScheme.primary, TemaSocio.oscuro.colorScheme.primary);
    expect(
      tema.scaffoldBackgroundColor,
      TemaSocio.oscuro.scaffoldBackgroundColor,
    );
    expect(tema.textTheme.bodyMedium?.fontFamily, AppTipografia.familiaTexto);
    expect(
      tema.textTheme.displayLarge?.fontFamily,
      AppTipografia.familiaTitulos,
    );
  });
}
