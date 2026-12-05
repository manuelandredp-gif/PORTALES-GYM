import 'dart:typed_data';

import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/core/errors/failure.dart';
import 'package:portales_gym/core/errors/result.dart';
import 'package:portales_gym/core/models/member_context.dart';
import 'package:portales_gym/core/models/progress.dart';
import 'package:portales_gym/data/feature_providers.dart';
import 'package:portales_gym/data/providers.dart';
import 'package:portales_gym/data/services/photo_compressor.dart';
import 'package:portales_gym/design_system/design_system.dart';
import 'package:portales_gym/socio/features/progress/measurements_panel.dart';
import 'package:portales_gym/socio/features/progress/progress_photos_panel.dart';
import 'package:portales_gym/socio/features/progress/progress_providers.dart';

import '../support/layout_previews.dart';
import '../support/phase7_fakes.dart';

const _member = MemberContext(
  id: 'member-a',
  gymId: 'gym-a',
  name: 'Socio de prueba',
  email: 'socio@portales.test',
  role: 'socio',
  memberCode: 'PG-T1',
  healthConsent: true,
  onboardingDone: true,
);

class _PassThroughCompressor extends PhotoCompressor {
  const _PassThroughCompressor();
  @override
  Future<Result<Uint8List>> compress(Uint8List input) async => Exito(input);
}

final _history = ProgressSnapshot(
  measurements: [
    BodyMeasurement(
      measuredOn: DateTime.utc(2026, 11, 1),
      values: const {MeasurementKind.waist: 81.5, MeasurementKind.arm: 34},
    ),
    BodyMeasurement(
      measuredOn: DateTime.utc(2026, 10, 15),
      values: const {MeasurementKind.waist: 83.25, MeasurementKind.hip: 98},
    ),
    BodyMeasurement(
      measuredOn: DateTime.utc(2026, 10, 1),
      values: const {MeasurementKind.waist: 85},
    ),
  ],
  photos: [
    ProgressPhoto(
      id: 'p1',
      takenOn: DateTime.utc(2026, 11, 1),
      storagePath: 'g/m/1.png',
    ),
    ProgressPhoto(
      id: 'p2',
      takenOn: DateTime.utc(2026, 10, 1),
      storagePath: 'g/m/2.png',
    ),
  ],
  photoLimit: 60,
);

Future<void> _mount(
  WidgetTester tester,
  FakeProgressRepository repo, {
  double textScale = 1,
  Future<Uint8List?> Function()? picker,
  Future<Uint8List?> Function()? camera,
}) async {
  phoneView(tester, textScale: textScale);
  await tester.pumpWidget(
    previewApp(
      theme: TemaSocio.oscuro,
      overrides: [
        progressRepositoryProvider.overrideWithValue(repo),
        photoCompressorProvider.overrideWithValue(
          const _PassThroughCompressor(),
        ),
        progressPhotoPickerProvider.overrideWithValue(
          picker ?? () async => Uint8List.fromList([1, 2, 3]),
        ),
        if (camera != null)
          progressCameraPickerProvider.overrideWithValue(camera),
        identidadSesionProvider.overrideWith((_) => Stream.value('member-a')),
        memberContextProvider.overrideWith((_) async => _member),
        clockProvider.overrideWithValue(
          Clock.fixed(DateTime.parse('2026-11-02T15:00:00Z')),
        ),
      ],
      child: const Scaffold(
        body: MobilePage(
          children: [
            MobileHeading(title: 'Tu progreso'),
            MeasurementsPanel(),
            SizedBox(height: 16),
            ProgressPhotosPanel(),
          ],
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// La página es un ListView perezoso: construye el elemento y lo centra.
Future<void> _see(WidgetTester tester, Finder finder) async {
  if (finder.evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      finder,
      200,
      scrollable: find.byType(Scrollable).first,
    );
  }
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await _see(tester, finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadPreviewFonts);

  testWidgets('estado vacío y validación local antes de llamar al servidor', (
    tester,
  ) async {
    final repo = FakeProgressRepository();
    await _mount(tester, repo);
    expect(find.text('Aún no registraste medidas.'), findsOneWidget);
    await _see(
      tester,
      find.text('Aún no tienes fotos. Una por mes ayuda a ver cambios.'),
    );
    await captureLayoutPreview(tester, 'fase7-progreso-vacio');

    await _tap(tester, find.text('Guardar medidas'));
    expect(find.text('Escribe al menos una medida.'), findsOneWidget);

    await _see(tester, find.widgetWithText(TextField, 'Cintura (cm)'));
    await tester.enterText(
      find.widgetWithText(TextField, 'Cintura (cm)'),
      '20',
    );
    await _tap(tester, find.text('Guardar medidas'));
    expect(find.textContaining('entre 40 y 250'), findsOneWidget);
    expect(repo.saved, isEmpty);

    await _see(tester, find.widgetWithText(TextField, 'Cintura (cm)'));
    await tester.enterText(
      find.widgetWithText(TextField, 'Cintura (cm)'),
      '80,5',
    );
    await _tap(tester, find.text('Guardar medidas'));
    expect(repo.saved.single, {MeasurementKind.waist: 80.5});
    expect(find.text('Medidas guardadas.'), findsOneWidget);
  });

  testWidgets('historial con gráfico, borrado confirmado y fotos privadas', (
    tester,
  ) async {
    final repo = FakeProgressRepository(initial: _history);
    await _mount(tester, repo);
    expect(
      find.bySemanticsLabel(RegExp('Tendencia de cintura: 3 registros')),
      findsOneWidget,
    );
    await captureLayoutPreview(tester, 'fase7-progreso-historial');
    await _see(tester, find.text('2 de 60 fotos'));
    await _tap(tester, find.text('Comparar fotos'));
    final comparison = find.byType(AlertDialog);
    expect(
      find.descendant(of: comparison, matching: find.text('01/10/2026')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: comparison, matching: find.text('01/11/2026')),
      findsOneWidget,
    );
    await tester.tap(
      find.descendant(of: comparison, matching: find.text('Cerrar')),
    );
    await tester.pumpAndSettle();
    expect(repo.added, isEmpty);
    expect(repo.deletedPhotos, isEmpty);
    await _see(tester, find.text('Agregar foto de la galería'));
    expect(find.text('No disponible'), findsNWidgets(2));
    await captureLayoutPreview(tester, 'fase7-progreso-fotos');

    await _see(tester, find.byTooltip('Borrar medidas del 01/11/2026'));
    await tester.tap(find.byTooltip('Borrar medidas del 01/11/2026'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(repo.deletedDays, isEmpty);
    await tester.tap(find.byTooltip('Borrar medidas del 01/11/2026'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Borrar'));
    await tester.pumpAndSettle();
    expect(repo.deletedDays.single, DateTime.utc(2026, 11, 1));

    await _tap(tester, find.text('Agregar foto de la galería'));
    expect(repo.added.single, [1, 2, 3]);
    expect(find.text('Foto guardada de forma privada.'), findsOneWidget);

    await _tap(tester, find.bySemanticsLabel('Foto del 01/11/2026. Abrir'));
    await tester.tap(find.text('Borrar foto'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Borrar'));
    await tester.pumpAndSettle();
    expect(repo.deletedPhotos.single.id, 'p1');
  });

  testWidgets('tomar foto con la cámara guarda; si falla, avisa del permiso', (
    tester,
  ) async {
    final repo = FakeProgressRepository(initial: _history);
    await _mount(tester, repo, camera: () async => Uint8List.fromList([9]));
    await _tap(tester, find.text('Tomar foto'));
    expect(repo.added.single, [9]);
    expect(find.text('Foto guardada de forma privada.'), findsOneWidget);

    final failing = FakeProgressRepository(initial: _history);
    await _mount(
      tester,
      failing,
      camera: () async => throw Exception('sin permiso'),
    );
    await _tap(tester, find.text('Tomar foto'));
    expect(failing.added, isEmpty);
    expect(find.textContaining('No se pudo abrir la cámara'), findsOneWidget);
  });

  testWidgets('límite de fotos, cancelación y errores del servidor', (
    tester,
  ) async {
    final repo = FakeProgressRepository(
      initial: ProgressSnapshot(
        measurements: const [],
        photos: _history.photos,
        photoLimit: 2,
      ),
    );
    await _mount(tester, repo, picker: () async => null);
    await _see(tester, find.text('Agregar foto de la galería'));
    expect(
      find.text('Llegaste al máximo. Borra alguna para subir otra.'),
      findsOneWidget,
    );
    final add = tester.widget<ButtonStyleButton>(
      find.ancestor(
        of: find.text('Agregar foto de la galería'),
        matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
      ),
    );
    expect(add.onPressed, isNull);

    repo.nextFailure = const DatosInvalidos('Valor fuera de rango para arm_cm');
    await tester.scrollUntilVisible(
      find.widgetWithText(TextField, 'Brazo (cm)'),
      -200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.enterText(find.widgetWithText(TextField, 'Brazo (cm)'), '30');
    await _tap(tester, find.text('Guardar medidas'));
    expect(find.text('Valor fuera de rango para arm_cm'), findsOneWidget);
  });

  testWidgets('sin conexión muestra la copia guardada y bloquea cambios', (
    tester,
  ) async {
    final repo = FakeProgressRepository(
      initial: ProgressSnapshot(
        measurements: _history.measurements,
        photos: _history.photos,
        photoLimit: 60,
        fromCache: true,
      ),
    );
    await _mount(tester, repo);
    expect(
      find.textContaining('Sin conexión: ves tus últimas medidas'),
      findsOneWidget,
    );
    await _see(
      tester,
      find.text('Sin conexión: las fotos se ven al recuperar internet.'),
    );
    await _see(tester, find.text('Agregar foto de la galería'));
    expect(find.text('Sin conexión'), findsNWidgets(2));
    final delete = tester.widget<IconButton>(
      find.ancestor(
        of: find.byIcon(Icons.delete_outline).first,
        matching: find.byType(IconButton),
      ),
    );
    expect(delete.onPressed, isNull);
  });

  testWidgets('error de carga ofrece reintento', (tester) async {
    final repo = FakeProgressRepository(loadFailure: const SinConexion());
    await _mount(tester, repo);
    expect(find.text('Reintentar medidas'), findsOneWidget);
    repo.loadFailure = null;
    await tester.tap(find.text('Reintentar medidas'));
    await tester.pumpAndSettle();
    expect(find.text('Aún no registraste medidas.'), findsOneWidget);
  });

  testWidgets('letra al 200 % en teléfono pequeño sin desbordes', (
    tester,
  ) async {
    await _mount(
      tester,
      FakeProgressRepository(initial: _history),
      textScale: 2,
    );
    await captureLayoutPreview(tester, 'fase7-progreso-200');
    await scrollWholePage(tester);
  });
}
