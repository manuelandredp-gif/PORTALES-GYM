import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/core/errors/failure.dart';
import 'package:portales_gym/core/errors/result.dart';
import 'package:portales_gym/data/providers.dart';
import 'package:portales_gym/socio/features/auth/application/auth_controller.dart';

import '../../../support/fake_auth_repository.dart';

ProviderContainer _contenedor(FakeAuthRepository fake) {
  final c = ProviderContainer(
    overrides: [authRepositoryProvider.overrideWithValue(fake)],
  );
  addTearDown(c.dispose);
  return c;
}

void main() {
  test('login correcto devuelve true y deja el estado sin error', () async {
    final fake = FakeAuthRepository();
    addTearDown(fake.dispose);
    final c = _contenedor(fake);

    final ok = await c
        .read(authControllerProvider.notifier)
        .iniciarSesion(correo: 'a@b.com', password: '12345678');

    expect(ok, isTrue);
    expect(fake.llamadasIniciarSesion, 1);
    expect(c.read(authControllerProvider).cargando, isFalse);
    expect(c.read(authControllerProvider).error, isNull);
  });

  test(
    'login fallido devuelve false y guarda el Failure en el estado',
    () async {
      final fake = FakeAuthRepository(
        siguienteResultado: const Fallo<void>(CredencialesInvalidas()),
      );
      addTearDown(fake.dispose);
      final c = _contenedor(fake);

      final ok = await c
          .read(authControllerProvider.notifier)
          .iniciarSesion(correo: 'a@b.com', password: 'malaclave');

      expect(ok, isFalse);
      expect(
        c.read(authControllerProvider).error,
        isA<CredencialesInvalidas>(),
      );
    },
  );

  test('limpiarError borra el error visible', () async {
    final fake = FakeAuthRepository(
      siguienteResultado: const Fallo<void>(SinConexion()),
    );
    addTearDown(fake.dispose);
    final c = _contenedor(fake);

    await c
        .read(authControllerProvider.notifier)
        .iniciarSesion(correo: 'a@b.com', password: '12345678');
    expect(c.read(authControllerProvider).error, isNotNull);

    c.read(authControllerProvider.notifier).limpiarError();
    expect(c.read(authControllerProvider).error, isNull);
  });

  test('recuperación de clave propaga el resultado del repositorio', () async {
    final fake = FakeAuthRepository();
    addTearDown(fake.dispose);
    final c = _contenedor(fake);

    final ok = await c
        .read(authControllerProvider.notifier)
        .enviarRecuperacion('a@b.com');
    expect(ok, isTrue);
  });
}
