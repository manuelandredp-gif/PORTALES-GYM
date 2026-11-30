import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/socio/features/training/programs_screen.dart';

void main() {
  testWidgets('muestra los 4 programas y abre el detalle', (tester) async {
    tester.view.physicalSize = const Size(390, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: ProgramsScreen()));
    for (final name in ['Volumen', 'Definición', 'Fuerza', 'Principiante']) {
      expect(find.text(name), findsOneWidget);
    }
    await tester.tap(find.text('Fuerza'));
    await tester.pumpAndSettle();
    expect(find.text('Objetivo'), findsOneWidget);
    expect(find.text('Ver mi rutina'), findsOneWidget);
  });
}
