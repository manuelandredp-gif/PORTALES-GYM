import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/admin/features/socios/socios_controller.dart';
import 'package:portales_gym/core/models/socio_resumen.dart';
import 'package:portales_gym/data/providers.dart';

import '../../../support/fake_socios_repository.dart';

SocioResumen _socio(String id, String nombre) =>
    SocioResumen(id: id, nombreCompleto: nombre);

ProviderContainer _contenedor(FakeSociosRepository fake) {
  final c = ProviderContainer(
    overrides: [sociosRepositoryProvider.overrideWithValue(fake)],
  );
  addTearDown(c.dispose);
  return c;
}

void main() {
  test('carga inicial trae la primera página', () async {
    final fake = FakeSociosRepository(
      resultado: FakeSociosRepository.pagina([_socio('1', 'Ana')], total: 1),
    );
    final c = _contenedor(fake);
    c.read(sociosControllerProvider); // fuerza build() + auto-carga
    // Deja correr microtasks/timers hasta que termine la carga.
    for (var i = 0; i < 5; i++) {
      await Future<void>.delayed(Duration.zero);
    }

    final s = c.read(sociosControllerProvider);
    expect(s.cargando, isFalse);
    expect(s.socios.single.nombreCompleto, 'Ana');
    expect(s.total, 1);
  });

  test('una respuesta vieja NO reemplaza a una búsqueda más nueva', () async {
    final fake = FakeSociosRepository(manual: true);
    final c = _contenedor(fake);
    final ctrl = c.read(sociosControllerProvider.notifier);
    await Future<void>.delayed(Duration.zero); // build() dispara una carga (req 1)

    // Dos búsquedas seguidas: 'vieja' (req 2) y 'nueva' (req 3).
    unawaited(ctrl.buscar('vieja'));
    unawaited(ctrl.buscar('nueva'));

    // Resuelve PRIMERO la más nueva, LUEGO la vieja.
    // pendientes: [0]=build, [1]='vieja', [2]='nueva'
    fake.pendientes[2].complete(
      FakeSociosRepository.pagina([_socio('n', 'Resultado NUEVO')], total: 1),
    );
    await Future<void>.delayed(Duration.zero);
    fake.pendientes[1].complete(
      FakeSociosRepository.pagina([_socio('v', 'Resultado VIEJO')], total: 1),
    );
    await Future<void>.delayed(Duration.zero);

    final s = c.read(sociosControllerProvider);
    expect(s.socios.single.nombreCompleto, 'Resultado NUEVO',
        reason: 'la respuesta vieja debe descartarse');
    expect(s.busqueda, 'nueva');
  });

  test('siguiente y previa cambian de página', () async {
    final fake = FakeSociosRepository(
      resultado: FakeSociosRepository.pagina(
        [_socio('1', 'Ana')],
        total: 45,
        porPagina: 20,
      ),
    );
    final c = _contenedor(fake);
    final ctrl = c.read(sociosControllerProvider.notifier);
    await Future<void>.delayed(Duration.zero);
    await ctrl.cargar(pagina: 0);

    expect(c.read(sociosControllerProvider).hayMas, isTrue);
    expect(c.read(sociosControllerProvider).hayPrevia, isFalse);

    await ctrl.siguientePagina();
    expect(fake.paginas.last, 1);
  });
}
