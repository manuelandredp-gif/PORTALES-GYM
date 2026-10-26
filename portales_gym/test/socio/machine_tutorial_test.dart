import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/admin/features/machines/machine_evidence_panel.dart';
import 'package:portales_gym/shared/utils/external_tutorial.dart';
import 'package:portales_gym/socio/features/machines/machine_screens.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('pe.portalesgym/external_tutorial');
  test('Only explicit HTTPS YouTube video links are accepted', () async {
    var calls = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (_) async {
          calls++;
          return true;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null),
    );
    for (final value in [
      'javascript:alert(1)',
      'https://youtube.com.evil.test/watch?v=ON8kg47QpOY',
      'https://user@youtube.com/watch?v=ON8kg47QpOY',
      'http://youtube.com/watch?v=ON8kg47QpOY',
      'https://youtube.com:8443/watch?v=ON8kg47QpOY',
      'https://youtube.com/watch?v=bad',
    ]) {
      expect(await openTutorial(value), isFalse);
    }
    expect(calls, 0);
    expect(
      await openTutorial('https://www.youtube.com/watch?v=ON8kg47QpOY'),
      isTrue,
    );
    expect(calls, 1);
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
    expect(find.text('Ver cómo se hace'), findsOneWidget);
    expect(
      find.text('Demostración externa de equipo equivalente'),
      findsOneWidget,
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
          expect(tutorialUri(v['url'] as String), isNotNull);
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
