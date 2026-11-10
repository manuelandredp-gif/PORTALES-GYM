import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/design_system/theme/tema_socio.dart';
import 'package:portales_gym/routing/member_redirect.dart';
import 'package:portales_gym/socio/features/machines/machine_guide_catalog.dart';
import 'package:portales_gym/socio/features/machines/machine_guide_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Every offline guide picture and demonstration is bundled', () async {
    for (final entry in MachineGuideCatalog.entries) {
      expect(
        (await rootBundle.load(entry.photoAsset)).lengthInBytes,
        greaterThan(1000),
      );
    }
    for (final video in MachineMediaAssets.byExercise.values) {
      expect((await rootBundle.load(video)).lengthInBytes, greaterThan(1000));
    }
  });

  test('Six photo pairs are six distinct guides; two remain provisional', () {
    final entries = MachineGuideCatalog.entries;
    expect(entries, hasLength(6));
    expect(entries.map((e) => e.code).toSet(), hasLength(6));
    expect(entries.where((e) => e.provisional).map((e) => e.code), [
      'PORTALES-002',
      'PORTALES-004',
    ]);
    expect(MachineGuideCatalog.byCode('PORTALES-007'), isNull);
  });

  test(
    'Offline guides are public but workout logging still requires login',
    () {
      String? redirect(String path) => memberRedirect(
        path: path,
        connected: true,
        signedIn: false,
        member: null,
        today: DateTime(2026, 10, 30),
      );
      for (final entry in MachineGuideCatalog.entries) {
        expect(redirect('/maquinas/guias/${entry.code}'), isNull);
      }
      expect(redirect('/m/PORTALES-003/entrenar'), '/login');
      expect(redirect('/maquinas/guias/PORTALES-007'), '/login');
    },
  );

  test('Only the six bundled demonstration paths can open as assets', () {
    expect(MachineMediaAssets.byExercise, hasLength(6));
    expect(
      MachineMediaAssets.contains('assets/videos/machines/shoulder-press.mp4'),
      isTrue,
    );
    expect(
      MachineMediaAssets.contains('assets/videos/machines/unknown.mp4'),
      isFalse,
    );
    expect(
      MachineMediaAssets.contains('/storage/emulated/0/private.mp4'),
      isFalse,
    );
  });

  testWidgets('Provisional guide remains readable with large text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      MaterialApp(
        theme: TemaSocio.oscuro,
        home: const MachineGuideScreen(code: 'PORTALES-002'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Identificación provisional'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Identificación provisional'), findsOneWidget);
    expect(find.textContaining('el recorrido y los seguros'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
