import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/admin/features/socios/socios_screen.dart';
import 'package:portales_gym/core/errors/result.dart';
import 'package:portales_gym/core/models/socio_resumen.dart';
import 'package:portales_gym/data/providers.dart';
import 'package:portales_gym/design_system/design_system.dart';

import '../../../support/fake_socios_repository.dart';

Widget _app(FakeSociosRepository fake) {
  return ProviderScope(
    overrides: [sociosRepositoryProvider.overrideWithValue(fake)],
    // SociosScreen es un panel: en la app vive dentro del Scaffold del shell.
    child: MaterialApp(
      theme: TemaAdmin.oscuro,
      home: const Scaffold(body: SociosScreen()),
    ),
  );
}

const _socios = [
  SocioResumen(id: '1', nombreCompleto: 'Diego Mamani', codigo: 'PG-001', onboardingHecho: true),
  SocioResumen(id: '2', nombreCompleto: 'Rosa Flores', codigo: 'PG-002'),
];

void main() {
  testWidgets('muestra los socios en la tabla', (tester) async {
    final fake = FakeSociosRepository(
      resultado: const Exito<List<SocioResumen>>(_socios),
    );
    await tester.pumpWidget(_app(fake));
    await tester.pumpAndSettle();

    expect(find.text('Diego Mamani'), findsOneWidget);
    expect(find.text('Rosa Flores'), findsOneWidget);
    expect(find.text('PG-001'), findsOneWidget);
  });

  testWidgets('sin socios muestra el mensaje de vacío', (tester) async {
    final fake = FakeSociosRepository(
      resultado: const Exito<List<SocioResumen>>([]),
    );
    await tester.pumpWidget(_app(fake));
    await tester.pumpAndSettle();

    expect(find.text('Todavía no hay socios para mostrar.'), findsOneWidget);
  });

  testWidgets('la búsqueda llega al repositorio', (tester) async {
    final fake = FakeSociosRepository(
      resultado: const Exito<List<SocioResumen>>(_socios),
    );
    await tester.pumpWidget(_app(fake));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'Diego');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    expect(fake.ultimaBusqueda, 'Diego');
  });
}
