import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/socio/features/machines/qr_camera_session.dart';
import 'package:portales_gym/socio/features/machines/qr_destination.dart';

void main() {
  test('finds a valid gym code after an unrelated code in the same frame', () {
    expect(
      firstGymQr([null, 'https://outside.example/login', '/entrada/portales']),
      '/entrada/portales',
    );
    expect(firstGymQr(['javascript:alert(1)', '/m/../../perfil']), isNull);
    expect(firstGymQr(['PORTALES-003', 'PORTALES-004']), '/m/PORTALES-003');
  });

  test('el QR de recepción conserva su código y descarta basura', () {
    expect(
      qrLocation('/entrada/portales?c=AB12CD'),
      '/entrada/portales?c=AB12CD',
    );
    expect(
      qrLocation('https://app.portales.pe/entrada/portales?c=AB12CD'),
      '/entrada/portales?c=AB12CD',
    );
    expect(qrLocation('/entrada/portales?c=<x>'), '/entrada/portales');
    expect(qrLocation('/m/PORTALES-001?c=AB12CD'), '/m/PORTALES-001');
  });

  test('el texto impreso de la entrada abre el registro de asistencia', () {
    expect(qrLocation('ENTRADA-portales'), '/entrada/portales');
    expect(qrLocation(' entrada-Portales '), '/entrada/portales');
    expect(qrLocation('PORTALES-001'), '/m/PORTALES-001');
  });

  test(
    'backgrounding during startup stops after permission completes',
    () async {
      final started = Completer<void>();
      final events = <String>[];
      final session = QrCameraSession(
        start: () async {
          events.add('start');
          await started.future;
        },
        stop: () async {
          events.add('stop');
        },
        dispose: () async {
          events.add('dispose');
        },
        onError: (error, stack) => fail('$error'),
      );
      final starting = session.setActive(true);
      await Future<void>.delayed(Duration.zero);
      final paused = session.setActive(false);
      expect(events, ['start']);
      started.complete();
      await starting;
      await paused;
      expect(events, ['start', 'stop']);
      expect(session.isActive, isFalse);
      await session.close();
    },
  );

  test('closing cancels queued startup and disposes exactly once', () async {
    final events = <String>[];
    final session = QrCameraSession(
      start: () async {
        events.add('start');
      },
      stop: () async {
        events.add('stop');
      },
      dispose: () async {
        events.add('dispose');
      },
      onError: (error, stack) => fail('$error'),
    );
    final pending = session.setActive(true);
    final closing = session.close();
    expect(identical(closing, session.close()), isTrue);
    await pending;
    await closing;
    await session.setActive(true);
    expect(events, ['stop', 'dispose']);
  });

  test('failed stop still releases camera and errors are reported', () async {
    final errors = <Object>[];
    var disposed = false;
    final session = QrCameraSession(
      start: () async {},
      stop: () async {
        throw StateError('native stop failure');
      },
      dispose: () async {
        disposed = true;
      },
      onError: (error, stack) {
        errors.add(error);
      },
    );
    await session.setActive(true);
    await session.close();
    expect(errors.single, isA<StateError>());
    expect(disposed, isTrue);
  });

  test(
    'permission denial is not automatically requested again on resume',
    () async {
      var denied = false, starts = 0;
      final session = QrCameraSession(
        start: () async {
          starts++;
          denied = true;
        },
        stop: () async {},
        dispose: () async {},
        canAutoStart: () => !denied,
        onError: (error, stack) => fail('$error'),
      );
      await session.setActive(true);
      await session.setActive(false);
      await session.setActive(true);
      expect(starts, 1);
      await session.restart();
      expect(starts, 2);
      await session.close();
    },
  );

  test('camera controls never run while hidden or after disposal', () async {
    var controls = 0;
    final session = QrCameraSession(
      start: () async {},
      stop: () async {},
      dispose: () async {},
      onError: (error, stack) => fail('$error'),
    );
    Future<void> control() async {
      controls++;
    }

    await session.control(control);
    await session.setActive(true);
    await session.control(control);
    await session.close();
    await session.control(control);
    expect(controls, 1);
  });
}
