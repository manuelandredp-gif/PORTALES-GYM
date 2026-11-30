import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/design_system/design_system.dart';
import 'package:portales_gym/socio/member_shell.dart';

void main() {
  Future<void> mountRegisterSheet(
    WidgetTester tester,
    List<String> actions, {
    double textScale = 1,
  }) => tester.pumpWidget(
    MaterialApp(
      theme: TemaSocio.oscuro,
      home: MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
        child: Scaffold(
          body: QuickRegisterSheet(
            onTraining: () => actions.add('training'),
            onWeight: () => actions.add('weight'),
            onMeasurements: () => actions.add('measurements'),
            onPhoto: () => actions.add('photo'),
            onFood: () => actions.add('food'),
            onCheckIn: () => actions.add('check-in'),
          ),
        ),
      ),
    ),
  );

  testWidgets('muestra las cinco acciones reales y conserva el check-in', (
    tester,
  ) async {
    final actions = <String>[];
    await mountRegisterSheet(tester, actions);

    expect(find.text('Registrar'), findsOneWidget);
    expect(find.text('Añade nueva información a tu progreso.'), findsOneWidget);
    expect(find.text('Entrenamiento'), findsOneWidget);
    expect(find.text('Peso'), findsOneWidget);
    expect(find.text('Medidas'), findsOneWidget);
    expect(find.text('Foto de progreso'), findsOneWidget);
    expect(find.text('Comida'), findsOneWidget);
    expect(find.text('Registrar mi entrada'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Semantics &&
            widget.properties.label == 'Peso. Actualiza tu peso',
      ),
      findsOneWidget,
    );

    for (final (:label, :action) in [
      (label: 'Entrenamiento', action: 'training'),
      (label: 'Peso', action: 'weight'),
      (label: 'Medidas', action: 'measurements'),
      (label: 'Foto de progreso', action: 'photo'),
      (label: 'Comida', action: 'food'),
    ]) {
      await tester.ensureVisible(find.text(label));
      await tester.tap(find.text(label));
      expect(actions.last, action);
    }
    await tester.scrollUntilVisible(
      find.text('Registrar mi entrada'),
      180,
      scrollable: find.byType(Scrollable),
    );
    tester.widget<OutlinedButton>(find.byType(OutlinedButton)).onPressed!();
    expect(actions.last, 'check-in');
  });

  testWidgets('permite navegar el centro Registrar con texto al 200 %', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await mountRegisterSheet(tester, <String>[], textScale: 2);
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Comida'),
      180,
      scrollable: find.byType(Scrollable),
    );
    expect(find.text('Comida'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
