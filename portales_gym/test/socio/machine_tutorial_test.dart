import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/admin/features/machines/machine_evidence_panel.dart';
import 'package:portales_gym/socio/features/machines/machine_animation.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Confirmed equipment has six distinct bundled demonstrations', () {
    final catalog = MachineAnimationCatalog.byCode;
    expect(catalog['PORTALES-001'], hasLength(2));
    expect(catalog['PORTALES-005'], hasLength(2));
    expect(catalog.containsKey('PORTALES-002'), isFalse);
    expect(catalog.containsKey('PORTALES-004'), isFalse);
    final assets = catalog.values
        .expand((clips) => clips)
        .map((clip) => clip.asset)
        .toSet();
    expect(assets, hasLength(6));
    for (final asset in assets) {
      expect(File(asset).existsSync(), isTrue);
      expect(File(asset).lengthSync(), greaterThan(1000));
    }
  });
  testWidgets('YouTube tutorials never initialize the MP4 player', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: MachineVideo(
            url: 'https://www.youtube.com/watch?v=ON8kg47QpOY',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Ver cómo se hace'), findsNothing);
    expect(find.text('Demostración no disponible.'), findsOneWidget);
    expect(
      find.text('Demostración externa de equipo equivalente'),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
  });
  final data = jsonDecode(
    File('../supabase/seed/datos/inventario_maquinas_lote_001.json')
        .readAsStringSync(),
  ) as Map<String, dynamic>;
  final machines = (data['machines'] as List).cast<Map<String, dynamic>>();
  test(
    'Inventory remains open and preserves pairs and uncertain identifications',
    () {
      expect(data['inventory_complete'], isFalse);
      expect(machines, hasLength(6));
      expect(machines.map((m) => m['id']).toSet(), hasLength(6));
      expect(
        machines
            .expand((m) => (m['photos'] as List).cast<Map<String, dynamic>>())
            .map((p) => p['sha256'])
            .toSet(),
        hasLength(12),
      );
      expect(
        machines.where((m) => m['confidence'] == 'provisional_geometry'),
        hasLength(2),
      );
      for (final machine in machines) {
        expect(machine['photos'], hasLength(2));
        expect(machine['operational_state'], 'not_verified');
        for (final v
            in (machine['videos'] as List).cast<Map<String, dynamic>>()) {
          expect(
            v['url'],
            startsWith('https://'),
          ); // Research provenance retained, never opened by the UI.
        }
      }
    },
  );
  testWidgets(
    'Evidence and uncertainty readable on a narrow screen at 200 percent',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: MachineEvidencePanel(
                evidence: Map<String, dynamic>.from(machines[1] as Map),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Identificación provisional'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
