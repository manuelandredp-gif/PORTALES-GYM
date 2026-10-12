import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/failure.dart';
import '../../../core/errors/result.dart';
import '../../../core/models/socio_resumen.dart';
import '../../../data/providers.dart';

/// Estado de la pantalla de socios: búsqueda, página, total, carga y error.
class SociosEstado {
  const SociosEstado({
    this.cargando = true,
    this.socios = const [],
    this.error,
    this.busqueda = '',
    this.pagina = 0,
    this.total = 0,
    this.porPagina = 20,
  });

  final bool cargando;
  final List<SocioResumen> socios;
  final Failure? error;
  final String busqueda;
  final int pagina;
  final int total;
  final int porPagina;

  bool get hayMas => (pagina + 1) * porPagina < total;
  bool get hayPrevia => pagina > 0;

  /// Número de la primera y última fila mostradas (1-based) para el pie "X–Y de Z".
  int get desde => total == 0 ? 0 : pagina * porPagina + 1;
  int get hasta => (pagina * porPagina + socios.length);

  SociosEstado copiarCon({
    bool? cargando,
    List<SocioResumen>? socios,
    Failure? error,
    bool limpiarError = false,
    String? busqueda,
    int? pagina,
    int? total,
  }) {
    return SociosEstado(
      cargando: cargando ?? this.cargando,
      socios: socios ?? this.socios,
      error: limpiarError ? null : (error ?? this.error),
      busqueda: busqueda ?? this.busqueda,
      pagina: pagina ?? this.pagina,
      total: total ?? this.total,
      porPagina: porPagina,
    );
  }
}

/// Carga y filtra los socios del gimnasio para la tabla del panel.
///
/// Coordina solicitudes concurrentes: cada carga lleva un número de secuencia y
/// solo la más reciente actualiza el estado, para que una respuesta lenta de una
/// búsqueda anterior no reemplace a una búsqueda más nueva.
class SociosController extends Notifier<SociosEstado> {
  // `_generacion` identifica el ciclo de vida actual (sube en cada build, p. ej.
  // tras invalidar). `_solicitud` numera las cargas DENTRO del ciclo. Ambos se
  // usan para descartar respuestas viejas y respuestas de un ciclo anterior.
  int _generacion = 0;
  int _solicitud = 0;

  @override
  SociosEstado build() {
    final gen = ++_generacion;
    _solicitud = 0;
    // Autocarga la primera página, pero defiere a cualquier petición explícita
    // (búsqueda/carga) del mismo ciclo que haya empezado antes de este microtask:
    // solo carga si sigue vivo, es el ciclo actual y nadie más pidió nada.
    Future.microtask(() {
      if (ref.mounted && gen == _generacion && _solicitud == 0) {
        cargar(pagina: 0);
      }
    });
    return const SociosEstado();
  }

  Future<void> cargar({int? pagina}) async {
    if (!ref.mounted) return; // no empezar si el provider ya se desechó
    final gen = _generacion;
    final req = ++_solicitud;
    final p = pagina ?? state.pagina;
    state = state.copiarCon(cargando: true, limpiarError: true);

    final resultado = await ref
        .read(sociosRepositoryProvider)
        .listarSocios(
          busqueda: state.busqueda,
          pagina: p,
          porPagina: state.porPagina,
        );

    // Descarta si el provider se desechó, si cambió el ciclo (rebuild/invalidate)
    // o si otra solicitud más reciente superó a esta.
    if (!ref.mounted || gen != _generacion || req != _solicitud) return;

    switch (resultado) {
      case Exito(:final valor):
        state = state.copiarCon(
          cargando: false,
          socios: valor.socios,
          total: valor.total,
          pagina: valor.pagina,
          limpiarError: true,
        );
      case Fallo(:final failure):
        state = state.copiarCon(
          cargando: false,
          error: failure,
          socios: const [],
          total: 0,
        );
    }
  }

  /// Cambia el texto de búsqueda y recarga desde la primera página.
  Future<void> buscar(String texto) async {
    state = state.copiarCon(busqueda: texto, pagina: 0);
    await cargar(pagina: 0);
  }

  /// Va a la página siguiente, si la hay.
  Future<void> siguientePagina() async {
    if (state.hayMas) await cargar(pagina: state.pagina + 1);
  }

  /// Va a la página anterior, si la hay.
  Future<void> paginaPrevia() async {
    if (state.hayPrevia) await cargar(pagina: state.pagina - 1);
  }
}

final sociosControllerProvider =
    NotifierProvider<SociosController, SociosEstado>(SociosController.new);
