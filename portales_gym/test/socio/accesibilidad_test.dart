import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/data/providers.dart';
import 'package:portales_gym/data/supabase/supabase_init.dart';
import 'package:portales_gym/socio/socio_app.dart';

import '../support/fake_auth_repository.dart';

/// Auditoría de accesibilidad con las pautas que trae Flutter
/// (las mismas que revisan las herramientas de auditoría de apps):
/// - Botones de al menos 48x48 (Android) y 44x44 (iOS).
/// - Todo botón con una etiqueta que lea el lector de pantalla.
/// - Contraste de texto suficiente (WCAG AA: 4.5:1; 3:1 en texto grande).
Future<void> _auditar(WidgetTester tester, EstadoConexion estado) async {
  final handle = tester.ensureSemantics();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        estadoConexionProvider.overrideWith((ref) async => estado),
        authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
      ],
      child: const SocioApp(),
    ),
  );
  await tester.pump();

  await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
  await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
  await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
  await expectLater(tester, meetsGuideline(textContrastGuideline));
  handle.dispose();
}

void main() {
  for (final estado in EstadoConexion.values) {
    testWidgets('pantalla de arranque accesible (${estado.name})', (
      tester,
    ) async {
      await _auditar(tester, estado);
    });
  }

  testWidgets('soporta letra al 200 % en un teléfono pequeño sin desbordarse', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          estadoConexionProvider.overrideWith(
            (ref) async => EstadoConexion.sinRespuesta,
          ),
          authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
        ],
        child: const SocioApp(),
      ),
    );
    await tester.pump();

    // Un desborde ("RenderFlex overflowed") se reporta como excepción.
    expect(tester.takeException(), isNull);
  });
}
