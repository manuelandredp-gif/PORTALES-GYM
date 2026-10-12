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
    await Future<void>.delayed(
      Duration.zero,
    ); // build() dispara una carga (req 1)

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
    expect(
      s.socios.single.nombreCompleto,
      'Resultado NUEVO',
      reason: 'la respuesta vieja debe descartarse',
    );
    expect(s.busqueda, 'nueva');
  });

  test('siguiente y previa recorren las páginas (ida y vuelta)', () async {
    // 45 filas, 20 por página → páginas 0,1,2.
    SociosEstado leer(ProviderContainer c) => c.read(sociosControllerProvider);
    final fake = FakeSociosRepository(
      resultado: FakeSociosRepository.pagina(
        [_socio('1', 'Ana')],
        total: 45,
        porPagina: 20,
      ),
    );
    final c = _contenedor(fake);
    c.read(sociosControllerProvider); // build() + auto-carga de la página 0
    for (var i = 0; i < 5; i++) {
      await Future<void>.delayed(Duration.zero); // deja asentar la auto-carga
    }
    final ctrl = c.read(sociosControllerProvider.notifier);

    expect(leer(c).pagina, 0);
    expect(leer(c).hayMas, isTrue);
    expect(leer(c).hayPrevia, isFalse);

    await ctrl.siguientePagina();
    expect(leer(c).pagina, 1);
    expect(fake.paginas.last, 1);
    expect(leer(c).hayPrevia, isTrue);

    await ctrl.siguientePagina();
    expect(leer(c).pagina, 2);
    expect(
      leer(c).hayMas,
      isFalse,
      reason: 'página 2 es la última (41–45 de 45)',
    );

    // En la última, "siguiente" no hace nada.
    final llamadasAntes = fake.llamadas;
    await ctrl.siguientePagina();
    expect(fake.llamadas, llamadasAntes);

    await ctrl.paginaPrevia();
    expect(leer(c).pagina, 1);
  });

  test('desechar el provider durante una carga no revienta', () async {
    final fake = FakeSociosRepository(manual: true);
    // Contenedor propio (sin addTearDown) porque lo desechamos a mano aquí.
    final c = ProviderContainer(
      overrides: [sociosRepositoryProvider.overrideWithValue(fake)],
    );
    final ctrl = c.read(sociosControllerProvider.notifier);
    unawaited(ctrl.cargar(pagina: 0)); // deja una carga en vuelo
    await Future<void>.delayed(Duration.zero);

    c.dispose(); // desecha el provider con la carga pendiente

    // Completar después del dispose no debe lanzar (el controlador lo ignora).
    expect(
      () => fake.pendientes.last.complete(
        FakeSociosRepository.pagina([_socio('1', 'Ana')], total: 1),
      ),
      returnsNormally,
    );
    await Future<void>.delayed(Duration.zero);
  });

  test(
    'una búsqueda inmediata tras build no la invalida la autocarga',
    () async {
      // La búsqueda empieza ANTES de que corra el microtask de autocarga.
      final fake = FakeSociosRepository(manual: true);
      final c = ProviderContainer(
        overrides: [sociosRepositoryProvider.overrideWithValue(fake)],
      );
      addTearDown(c.dispose);
      final ctrl = c.read(sociosControllerProvider.notifier);

      unawaited(ctrl.buscar('ana')); // req 1, antes del microtask
      await Future<void>.delayed(
        Duration.zero,
      ); // corre el microtask de autocarga

      // La autocarga debe HABERSE SALTADO (ya había una petición): una sola llamada.
      expect(
        fake.llamadas,
        1,
        reason: 'la autocarga no debe ejecutarse si ya hubo búsqueda',
      );
      expect(fake.busquedas.single, 'ana');

      fake.pendientes.single.complete(
        FakeSociosRepository.pagina([_socio('1', 'Ana')], total: 1),
      );
      await Future<void>.delayed(Duration.zero);
      expect(
        c.read(sociosControllerProvider).socios.single.nombreCompleto,
        'Ana',
      );
    },
  );

  test('desechar antes del microtask: no carga y no revienta', () async {
    final fake = FakeSociosRepository(manual: true);
    final c = ProviderContainer(
      overrides: [sociosRepositoryProvider.overrideWithValue(fake)],
    );
    c.read(sociosControllerProvider); // build() programa la autocarga
    c.dispose(); // se desecha ANTES de que corra el microtask
    await Future<void>.delayed(Duration.zero);

    expect(fake.llamadas, 0, reason: 'un provider desechado no debe cargar');
  });

  test('invalidar y recrear vuelve a cargar (nuevo ciclo)', () async {
    final fake = FakeSociosRepository(
      resultado: FakeSociosRepository.pagina([_socio('1', 'Ana')], total: 1),
    );
    final c = _contenedor(fake);
    c.read(sociosControllerProvider);
    for (var i = 0; i < 5; i++) {
      await Future<void>.delayed(Duration.zero);
    }
    expect(fake.llamadas, 1);

    c.invalidate(sociosControllerProvider); // nuevo Notifier, nuevo ciclo
    c.read(sociosControllerProvider);
    for (var i = 0; i < 5; i++) {
      await Future<void>.delayed(Duration.zero);
    }
    expect(
      fake.llamadas,
      2,
      reason: 'el ciclo recreado debe autocargar de nuevo',
    );
    expect(
      c.read(sociosControllerProvider).socios.single.nombreCompleto,
      'Ana',
    );
  });
}
