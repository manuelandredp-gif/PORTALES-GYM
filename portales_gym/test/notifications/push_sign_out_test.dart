import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/core/errors/result.dart';
import 'package:portales_gym/data/providers.dart';
import 'package:portales_gym/shared/notifications/push_coordinator.dart';
import 'package:portales_gym/socio/features/auth/member_sign_out.dart';
import 'package:portales_gym/socio/features/notifications/notification_providers.dart';

import '../support/fake_auth_repository.dart';
import 'push_safety_test.dart' show FakeDevice, FakeRepository;

void main() {
  late FakeDevice device;
  late FakeRepository repo;
  late DateTime clock;
  String? user;
  PushCoordinator build() {
    final c = PushCoordinator(
      device: device,
      repository: repo,
      currentUser: () => user,
      installation: () async => 'installation',
      platform: 'android',
      now: () => clock,
    );
    addTearDown(c.dispose);
    return c;
  }

  setUp(() {
    device = FakeDevice();
    repo = FakeRepository();
    clock = DateTime.utc(2026, 11, 28, 8);
    user = 'a';
  });

  test(
    'cerrar sesión borra el token en el servidor con la sesión válida',
    () async {
      final push = build();
      expect(await push.synchronize(), PushStatus.registered);
      await push.releaseBeforeSignOut();
      expect(repo.removed, ['a']);
      expect(device.calls.last, 'reset');
    },
  );

  test(
    'al volver a la app no repite la red si el registro es reciente',
    () async {
      final push = build();
      await push.synchronize();
      expect(repo.registered, ['a']);
      clock = clock.add(const Duration(hours: 2));
      expect(await push.synchronize(onlyIfStale: true), PushStatus.registered);
      expect(repo.registered, ['a'], reason: 'no debe volver a registrar');

      clock = clock.add(const Duration(hours: 11));
      await push.synchronize(onlyIfStale: true);
      expect(repo.registered, ['a', 'a'], reason: 'pasadas 12 h sí sincroniza');
    },
  );

  test('otra cuenta o tras cerrar sesión siempre sincroniza', () async {
    final push = build();
    await push.synchronize();
    await push.releaseBeforeSignOut();
    await push.synchronize(onlyIfStale: true);
    expect(repo.registered, ['a', 'a']);
    user = 'b';
    await push.synchronize(onlyIfStale: true);
    expect(repo.registered.last, 'b');
  });

  testWidgets('cerrar sesión del socio libera el token antes de salir', (
    tester,
  ) async {
    final calls = <String>[];
    final auth = _RecordingAuth(() => calls.add('cerrarSesion'));
    addTearDown(auth.dispose);
    Widget app(bool coordinatorAlive) => ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(auth),
        pushCoordinatorProvider.overrideWithValue(_SpyCoordinator(calls)),
      ],
      child: MaterialApp(
        home: Consumer(
          builder: (context, ref, _) {
            if (coordinatorAlive) ref.watch(pushCoordinatorProvider);
            return TextButton(
              onPressed: () => signOutMember(ref),
              child: const Text('Salir'),
            );
          },
        ),
      ),
    );
    await tester.pumpWidget(app(true));
    await tester.tap(find.text('Salir'));
    await tester.pump();
    expect(calls, ['release', 'cerrarSesion']);
    expect(auth.haySesion, false);

    // Sin coordinador creado (PushLifecycle no montado) no lo crea solo para salir.
    calls.clear();
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(app(false));
    await tester.tap(find.text('Salir'));
    await tester.pump();
    expect(calls, ['cerrarSesion']);
  });
}

class _SpyCoordinator implements PushCoordinator {
  _SpyCoordinator(this.calls);
  final List<String> calls;
  @override
  Future<void> releaseBeforeSignOut() async => calls.add('release');
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _RecordingAuth extends FakeAuthRepository {
  _RecordingAuth(this.onSignOut) : super(sesionInicial: true);
  final void Function() onSignOut;
  @override
  Future<Result<void>> cerrarSesion() {
    onSignOut();
    return super.cerrarSesion();
  }
}
