import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/failure.dart';
import '../../../core/errors/result.dart';
import '../../../core/models/socio_resumen.dart';
import '../../../data/providers.dart';

/// Estado de la pantalla de socios: la búsqueda escrita, si está cargando, la
/// lista y el último error.
class SociosEstado {
  const SociosEstado({
    this.cargando = true,
    this.socios = const [],
    this.error,
    this.busqueda = '',
  });

  final bool cargando;
  final List<SocioResumen> socios;
  final Failure? error;
  final String busqueda;

  SociosEstado copiarCon({
    bool? cargando,
    List<SocioResumen>? socios,
    Failure? error,
    bool limpiarError = false,
    String? busqueda,
  }) {
    return SociosEstado(
      cargando: cargando ?? this.cargando,
      socios: socios ?? this.socios,
      error: limpiarError ? null : (error ?? this.error),
      busqueda: busqueda ?? this.busqueda,
    );
  }
}

/// Carga y filtra los socios del gimnasio para la tabla del panel.
class SociosController extends Notifier<SociosEstado> {
  @override
  SociosEstado build() {
    // Primera carga al entrar a la pantalla.
    Future.microtask(cargar);
    return const SociosEstado();
  }

  Future<void> cargar() async {
    state = state.copiarCon(cargando: true, limpiarError: true);
    final resultado = await ref
        .read(sociosRepositoryProvider)
        .listarSocios(busqueda: state.busqueda);
    switch (resultado) {
      case Exito(:final valor):
        state = state.copiarCon(cargando: false, socios: valor, limpiarError: true);
      case Fallo(:final failure):
        state = state.copiarCon(cargando: false, error: failure, socios: const []);
    }
  }

  /// Cambia el texto de búsqueda y recarga.
  Future<void> buscar(String texto) async {
    state = state.copiarCon(busqueda: texto);
    await cargar();
  }
}

final sociosControllerProvider =
    NotifierProvider<SociosController, SociosEstado>(SociosController.new);
