import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/admin/features/auth/admin_auth_controller.dart';
import 'package:portales_gym/core/errors/failure.dart';
import 'package:portales_gym/core/errors/result.dart';
import 'package:portales_gym/data/providers.dart';

import '../../../support/fake_auth_repository.dart';
import '../../../support/fake_perfil_repository.dart';

ProviderContainer _contenedor(
  FakeAuthRepository auth,
  FakePerfilRepository perfil,
) {
  final c = ProviderContainer(
    overrides: [
      authRepositoryProvider.overrideWithValue(auth),
      perfilRepositoryProvider.overrideWithValue(perfil),
    ],
  );
  addTearDown(c.dispose);
  return c;
}

void main() {
  test('staff (admin) entra: true, sin error y con sesión', () async {
    final auth = FakeAuthRepository();
    addTearDown(auth.dispose);
    final perfil = FakePerfilRepository(
      resultado: const Exito<String?>('admin'),
    );
    final c = _contenedor(auth, perfil);

    final ok = await c
        .read(adminAuthControllerProvider.notifier)
        .entrar(correo: 'rosa@portales.test', password: 'portales123');

    expect(ok, isTrue);
    expect(auth.haySesion, isTrue);
    expect(c.read(adminAuthControllerProvider).error, isNull);
  });

  test(
    'credenciales inválidas: false y no verifica rol ni deja sesión',
    () async {
      final auth = FakeAuthRepository(
        siguienteResultado: const Fallo<void>(CredencialesInvalidas()),
      );
      addTearDown(auth.dispose);
      final perfil = FakePerfilRepository();
      final c = _contenedor(auth, perfil);

      final ok = await c
          .read(adminAuthControllerProvider.notifier)
          .entrar(correo: 'x@y.com', password: 'malaclave');

      expect(ok, isFalse);
      expect(auth.haySesion, isFalse);
      expect(
        perfil.llamadas,
        0,
        reason: 'no debe consultar el rol si el login falló',
      );
      expect(
        c.read(adminAuthControllerProvider).error,
        isA<CredencialesInvalidas>(),
      );
    },
  );

  test(
    'socio con credenciales válidas: se le niega y se cierra su sesión',
    () async {
      final auth = FakeAuthRepository();
      addTearDown(auth.dispose);
      final perfil = FakePerfilRepository(
        resultado: const Exito<String?>('socio'),
      );
      final c = _contenedor(auth, perfil);

      final ok = await c
          .read(adminAuthControllerProvider.notifier)
          .entrar(correo: 'diego@portales.test', password: 'portales123');

      expect(ok, isFalse);
      expect(
        auth.haySesion,
        isFalse,
        reason: 'un socio no debe quedar con sesión en el panel',
      );
      expect(
        c.read(adminAuthControllerProvider).error,
        isA<SinAccesoAlPanel>(),
      );
    },
  );

  test('coach entra (rol de staff)', () async {
    final auth = FakeAuthRepository();
    addTearDown(auth.dispose);
    final perfil = FakePerfilRepository(
      resultado: const Exito<String?>('coach'),
    );
    final c = _contenedor(auth, perfil);

    final ok = await c
        .read(adminAuthControllerProvider.notifier)
        .entrar(correo: 'coach@portales.test', password: 'portales123');

    expect(ok, isTrue);
    expect(auth.haySesion, isTrue);
  });
}
