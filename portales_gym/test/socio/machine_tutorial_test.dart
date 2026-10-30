import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:video_player/video_player.dart';
import 'package:portales_gym/admin/features/machines/machine_evidence_panel.dart';
import 'package:portales_gym/socio/features/machines/machine_animation.dart';
import 'package:portales_gym/socio/features/machines/machine_usage_guide.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('Own video can be paused, scrubbed and opened full screen', (
    tester,
  ) async {
    final controller = _TutorialController();
    var toggles = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MachineTutorialPlayer(
            controller: controller,
            onToggle: () async {
              toggles++;
            },
          ),
        ),
      ),
    );
    await tester.tap(find.byTooltip('Reproducir'));
    expect(toggles, 1);
    controller.value = controller.value.copyWith(isPlaying: true);
    await tester.pump();
    expect(find.byTooltip('Pausar'), findsOneWidget);
    await tester.tap(find.byTooltip('Volver al inicio'));
    expect(controller.lastSeek, Duration.zero);
    await tester.drag(find.byType(Slider), const Offset(100, 0));
    expect(controller.lastSeek, greaterThan(Duration.zero));
    expect(controller.lastSeek, lessThanOrEqualTo(const Duration(seconds: 30)));
    await tester.tap(find.byTooltip('Ver en pantalla completa'));
    await tester.pumpAndSettle();
    expect(find.text('Demostración'), findsOneWidget);
    expect(find.byTooltip('Pausar'), findsOneWidget);
    await tester.tap(find.byTooltip('Pausar'));
    expect(toggles, 2);
    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    await controller.dispose();
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'Dual machine switches the bundled video and its movement guide',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: MachineDemonstration(machineCode: 'PORTALES-005'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('Demostración 3D de equipo equivalente'),
        findsOneWidget,
      );
      expect(
        tester.widget<MachineVideo>(find.byType(MachineVideo)).url,
        'assets/videos/machines/hip-abduction.mp4',
      );
      expect(
        find.textContaining('parte exterior de los muslos'),
        findsOneWidget,
      );
      final adduction = find.widgetWithText(ChoiceChip, 'Aducción de cadera');
      await tester.ensureVisible(adduction);
      await tester.tap(adduction);
      await tester.pumpAndSettle();
      expect(
        find.textContaining('parte interior de los muslos'),
        findsOneWidget,
      );
      expect(find.textContaining('parte exterior de los muslos'), findsNothing);
      expect(
        tester.widget<MachineVideo>(find.byType(MachineVideo)).url,
        'assets/videos/machines/hip-adduction.mp4',
      );
      expect(find.text('1. Prepara la máquina'), findsOneWidget);
      expect(find.text('2. Colócate'), findsOneWidget);
      expect(find.text('3. Haz el movimiento'), findsOneWidget);
      expect(find.text('Errores que debes evitar'), findsOneWidget);
      expect(find.textContaining('equipo equivalente'), findsOneWidget);
      await tester.pumpWidget(const MaterialApp(home: SizedBox()));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  test('Only native HTTPS MP4 tutorials are accepted', () {
    expect(
      MachineVideo.isSupported('assets/videos/tutorials/hip-adduction.mp4'),
      isFalse,
    );
    expect(
      MachineVideo.isSupported('assets/videos/tutorials/unknown.mp4'),
      isFalse,
    );
    expect(
      MachineVideo.isSupported('https://gym.example/tutorial.mp4?token=x'),
      isTrue,
    );
    expect(
      MachineVideo.isSupported('assets/videos/machines/shoulder-press.mp4'),
      isFalse,
    );
    expect(
      MachineVideo.isSupported('https://www.youtube.com/watch?v=example'),
      isFalse,
    );
    expect(
      MachineVideo.isSupported('http://gym.example/tutorial.mp4'),
      isFalse,
    );
  });

  test('Six guides remain available while own recordings are pending', () {
    final catalog = MachineAnimationCatalog.byCode;
    expect(catalog['PORTALES-001'], hasLength(2));
    expect(catalog['PORTALES-005'], hasLength(2));
    expect(catalog.containsKey('PORTALES-002'), isFalse);
    expect(catalog.containsKey('PORTALES-004'), isFalse);
    final exercises = catalog.values
        .expand((clips) => clips)
        .map((clip) => clip.file)
        .toSet();
    expect(exercises, hasLength(6));
    expect(MachineUsageGuide.byExercise.keys.toSet(), exercises);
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

class _TutorialController extends VideoPlayerController {
  _TutorialController()
    : super.networkUrl(Uri.parse('https://gym.example/demo.mp4')) {
    value = const VideoPlayerValue(
      duration: Duration(seconds: 30),
      position: Duration(seconds: 5),
      size: Size(640, 360),
      isInitialized: true,
    );
  }

  Duration lastSeek = const Duration(seconds: 5);

  @override
  Future<void> seekTo(Duration position) async {
    lastSeek = position;
    value = value.copyWith(position: position);
  }
}
