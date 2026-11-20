import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:portales_gym/design_system/design_system.dart';
import 'package:portales_gym/socio/features/machines/qr_scanner_screen.dart';

import '../support/fake_qr_camera.dart';
import '../support/layout_previews.dart';

void main() {
  late FakeQrCamera camera;
  late MobileScannerPlatform original;
  late GoRouter router;
  setUpAll(loadPreviewFonts);
  setUp(() {
    original = MobileScannerPlatform.instance;
    camera = FakeQrCamera();
    MobileScannerPlatform.instance = camera;
    MobileScannerController.resetPlatformSessionOwner();
    router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (_, _) => const QrScannerScreen()),
        GoRoute(
          path: '/m/:code',
          builder: (_, state) =>
              Scaffold(body: Text('Máquina ${state.pathParameters['code']}')),
        ),
        GoRoute(
          path: '/entrada/:code',
          builder: (_, _) => const Scaffold(body: Text('Entrada del gimnasio')),
        ),
        GoRoute(
          path: '/maquinas',
          builder: (_, _) => const Scaffold(body: Text('Consulta manual')),
        ),
        GoRoute(
          path: '/otra',
          builder: (_, _) => const Scaffold(body: Text('Otra pantalla')),
        ),
      ],
    );
  });
  tearDown(() async {
    router.dispose();
    await camera.closeStreams();
    MobileScannerPlatform.instance = original;
    MobileScannerController.resetPlatformSessionOwner();
  });

  Future<void> show(
    WidgetTester tester, {
    double width = 390,
    double scale = 1,
  }) async {
    tester.view.physicalSize = Size(width, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp.router(
        debugShowCheckedModeBanner: false,
        theme: TemaSocio.oscuro,
        routerConfig: router,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: RepaintBoundary(key: const ValueKey('preview'), child: child!),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }

  testWidgets('QR-only scanning exposes working torch and camera controls', (
    tester,
  ) async {
    await show(tester);
    expect(camera.starts.single.formats, [BarcodeFormat.qrCode]);
    expect(camera.starts.single.returnImage, isFalse);
    expect(camera.window, isNotNull);
    expect(camera.window!.width, greaterThan(0));
    await captureLayoutPreview(tester, 'qr-390');
    await tester.ensureVisible(find.text('Encender linterna'));
    await tester.tap(find.text('Encender linterna'));
    await tester.pumpAndSettle();
    expect(camera.toggles, 1);
    expect(find.text('Apagar linterna'), findsOneWidget);
    await tester.tap(find.text('Cambiar cámara'));
    await tester.pumpAndSettle();
    expect(camera.starts.last.cameraDirection, CameraFacing.front);
    expect(tester.takeException(), isNull);
    await close(tester);
    expect(camera.disposals, 1);
  });

  testWidgets(
    'unrelated QR remains recoverable and repeated valid frames navigate once',
    (tester) async {
      await show(tester);
      camera.scan(['https://outside.example/login']);
      await tester.pumpAndSettle();
      expect(find.textContaining('Ese QR no corresponde'), findsOneWidget);
      camera.scan(['https://outside.example/login', 'PORTALES-003']);
      camera.scan(['PORTALES-003']);
      await tester.pumpAndSettle();
      expect(router.routeInformationProvider.value.uri.path, '/m/PORTALES-003');
      expect(find.text('Máquina PORTALES-003'), findsOneWidget);
      expect(camera.disposals, 1);
      await close(tester);
    },
  );

  testWidgets(
    'permission denial explains recovery and resumes only after explicit retry',
    (tester) async {
      camera.denied = true;
      await show(tester);
      expect(find.text('Activa el permiso de cámara'), findsOneWidget);
      expect(camera.starts, hasLength(1));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pumpAndSettle();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(camera.starts, hasLength(1));
      camera.denied = false;
      await tester.ensureVisible(find.text('Reintentar cámara'));
      await tester.tap(find.text('Reintentar cámara'));
      await tester.pumpAndSettle();
      expect(camera.starts, hasLength(2));
      expect(find.text('Activa el permiso de cámara'), findsNothing);
      await close(tester);
    },
  );

  testWidgets(
    'covered routes and background suspend the camera, then resume it',
    (tester) async {
      await show(tester);
      unawaited(router.push('/otra'));
      await tester.pumpAndSettle();
      expect(camera.stops, greaterThanOrEqualTo(1));
      final starts = camera.starts.length;
      router.pop();
      await tester.pumpAndSettle();
      expect(camera.starts.length, starts + 1);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pumpAndSettle();
      final paused = camera.stops;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(camera.starts.length, starts + 2);
      expect(camera.stops, paused);
      await close(tester);
    },
  );

  testWidgets('manual fallback is reachable at 200 percent on a 320px phone', (
    tester,
  ) async {
    await show(tester, width: 320, scale: 2);
    expect(tester.takeException(), isNull);
    await captureLayoutPreview(tester, 'qr-320-texto200');
    await tester.ensureVisible(find.text('Introducir código manualmente'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Introducir código manualmente'));
    await tester.pumpAndSettle();
    expect(router.routeInformationProvider.value.uri.path, '/maquinas');
    expect(find.text('Consulta manual'), findsOneWidget);
    expect(camera.disposals, 1);
    await close(tester);
  });
}
