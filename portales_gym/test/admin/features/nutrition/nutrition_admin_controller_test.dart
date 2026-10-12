import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/admin/features/nutrition/nutrition_admin_controller.dart';
import 'package:portales_gym/core/errors/result.dart';
import 'package:portales_gym/core/repositories/admin_nutrition_repository.dart';
import 'package:portales_gym/data/feature_providers.dart';
import 'package:portales_gym/data/providers.dart';

import '../../../support/fake_admin_nutrition_repository.dart';

const _otroGym = NutricionAdminDatos(
  politicas: [PoliticaNutricion(id: 'pol_b', etiqueta: 'B', version: 1)],
  politicaActual: 'pol_b',
  recetas: [],
);
Future<void> _flush(ProviderContainer c) async {
  await c.pump();
  await Future<void>.delayed(Duration.zero);
  await c.pump();
  await Future<void>.delayed(Duration.zero);
}

Future<ProviderContainer> _container(
  FakeAdminNutritionRepository fake,
  StreamController<String?> ses,
) async {
  final c = ProviderContainer(
    overrides: [
      adminNutritionRepositoryProvider.overrideWithValue(fake),
      identidadSesionProvider.overrideWith((ref) async* {
        yield 'admin-a';
        yield* ses.stream;
      }),
    ],
  );
  final sub = c.listen(nutricionAdminControllerProvider, (_, _) {});
  addTearDown(() async {
    sub.close();
    c.dispose();
    await ses.close();
  });
  await c.read(identidadSesionProvider.future);
  await _flush(c);
  return c;
}

void main() {
  test('dos recargas manuales descartan la respuesta antigua', () async {
    final fake = FakeAdminNutritionRepository(manual: true);
    final c = await _container(fake, StreamController<String?>.broadcast());
    final ctrl = c.read(nutricionAdminControllerProvider.notifier);
    final nueva = ctrl.cargar();
    expect(fake.cargasPendientes.length, 2);
    fake.cargasPendientes[1].complete(const Exito(_otroGym));
    await nueva;
    fake.cargasPendientes[0].complete(
      Exito(FakeAdminNutritionRepository().datos),
    );
    await _flush(c);
    expect(
      c.read(nutricionAdminControllerProvider).datos?.politicaActual,
      'pol_b',
    );
  });
  test('dos UID autenticados descartan la respuesta de otra cuenta', () async {
    final fake = FakeAdminNutritionRepository(manual: true);
    final ses = StreamController<String?>.broadcast();
    final c = await _container(fake, ses);
    ses.add('admin-b');
    await _flush(c);
    expect(fake.cargasPendientes.length, 2);
    fake.cargasPendientes[1].complete(const Exito(_otroGym));
    await _flush(c);
    fake.cargasPendientes[0].complete(
      Exito(FakeAdminNutritionRepository().datos),
    );
    await _flush(c);
    expect(
      c.read(nutricionAdminControllerProvider).datos?.politicaActual,
      'pol_b',
    );
  });
  test('logout limpia datos y bloquea escrituras', () async {
    final fake = FakeAdminNutritionRepository();
    final ses = StreamController<String?>.broadcast();
    final c = await _container(fake, ses);
    expect(c.read(nutricionAdminControllerProvider).datos, isNotNull);
    ses.add(null);
    await _flush(c);
    expect(c.read(nutricionAdminControllerProvider).datos, isNull);
    expect(
      await c
          .read(nutricionAdminControllerProvider.notifier)
          .fijarPolitica('pol_b'),
      isFalse,
    );
    expect(fake.politicasFijadas, isEmpty);
  });
  test('bloquea el doble guardado', () async {
    final fake = FakeAdminNutritionRepository();
    final c = await _container(fake, StreamController<String?>.broadcast());
    final ctrl = c.read(nutricionAdminControllerProvider.notifier);
    final primero = ctrl.alternarReceta('r1', false);
    expect(await ctrl.alternarReceta('r2', true), isFalse);
    expect(await primero, isTrue);
    expect(fake.toggles.length, 1);
  });
}
