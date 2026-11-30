import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/design_system/design_system.dart';
import 'package:portales_gym/socio/features/onboarding/presentation/onboarding_visuals.dart';

void main() {
  testWidgets('el contador muestra la posición real, no "de 14"', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      MaterialApp(
        theme: TemaSocio.oscuro,
        home: const Scaffold(
          body: SingleChildScrollView(
            // Paso interno 5 = cuarto visible de 11 en el formulario breve.
            child: QuestionHero(step: 5, position: 4, total: 11),
          ),
        ),
      ),
    );
    expect(find.text('PASO 4 / 11'), findsOneWidget);
    expect(find.bySemanticsLabel('Paso 4 de 11'), findsOneWidget);
    expect(find.textContaining('/ 14'), findsNothing);
    semantics.dispose();
  });
}
