import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/failure.dart';
import '../../../core/errors/result.dart';
import '../../../core/repositories/admin_nutrition_repository.dart';
import '../../../data/feature_providers.dart';
import '../../../data/providers.dart';

/// Estado de la pantalla de administración nutricional.
class NutricionAdminEstado {
  const NutricionAdminEstado({
    this.cargando = true,
    this.datos,
    this.error,
    this.guardando = false,
  });

  final bool cargando;
  final NutricionAdminDatos? datos;
  final Failure? error;

  /// `true` mientras se guarda un cambio (toggle o política).
  final bool guardando;

  NutricionAdminEstado copiarCon({
    bool? cargando,
    NutricionAdminDatos? datos,
    Failure? error,
    bool limpiarError = false,
    bool? guardando,
  }) {
    return NutricionAdminEstado(
      cargando: cargando ?? this.cargando,
      datos: datos ?? this.datos,
      error: limpiarError ? null : (error ?? this.error),
      guardando: guardando ?? this.guardando,
    );
  }
}

/// Carga y modifica la administración nutricional del gimnasio.
///
/// Aísla por sesión: una `generación` por ciclo descarta respuestas de una carga
/// anterior o de otra cuenta, y al cambiar la sesión se invalida y recarga (para
/// no retener los ajustes del gimnasio anterior tras logout/cambio de cuenta).
/// Las escrituras las rechaza el backend si el usuario no es owner/admin; la UI
/// además oculta los controles para coach, y el controlador bloquea el doble
/// guardado.
class NutricionAdminController extends Notifier<NutricionAdminEstado> {
  int _generacion = 0;
  int _solicitud = 0;

  AdminNutritionRepository get _repo =>
      ref.read(adminNutritionRepositoryProvider);

  @override
  NutricionAdminEstado build() {
    final uid = ref.watch(identidadSesionProvider).asData?.value;
    final gen = ++_generacion;
    final solicitud = ++_solicitud;
    if (uid != null) {
      Future.microtask(() async {
        if (_vigente(gen, uid) && solicitud == _solicitud) await cargar();
      });
    }
    // Rebuild por identidad limpia inmediatamente los datos de la otra cuenta.
    return NutricionAdminEstado(
      cargando: uid != null,
      error: uid == null ? const SesionNecesaria() : null,
    );
  }

  bool _vigente(int gen, String uid) =>
      ref.mounted &&
      gen == _generacion &&
      ref.read(identidadSesionProvider).asData?.value == uid;

  Future<void> cargar() async {
    if (!ref.mounted) return;
    final uid = ref.read(identidadSesionProvider).asData?.value;
    if (uid == null) return;
    final gen = _generacion;
    final solicitud = ++_solicitud;
    state = state.copiarCon(cargando: true, limpiarError: true);
    final r = await _repo.cargar();
    // Descarta si el provider se desechó o si cambió el ciclo (sesión/recarga).
    if (!_vigente(gen, uid) || solicitud != _solicitud) return;
    switch (r) {
      case Exito(:final valor):
        state = NutricionAdminEstado(cargando: false, datos: valor);
      case Fallo(:final failure):
        // Al cambiar de cuenta, no retengas los datos del gimnasio anterior.
        state = NutricionAdminEstado(cargando: false, error: failure);
    }
  }

  /// Cambia la habilitación de una receta y recarga. Devuelve `true` si guardó.
  Future<bool> alternarReceta(String recetaId, bool habilitada) async {
    return _guardar(
      () => _repo.habilitarReceta(recetaId, habilitada: habilitada),
    );
  }

  /// Fija la política nutricional del gimnasio y recarga.
  Future<bool> fijarPolitica(String politicaId) async {
    return _guardar(() => _repo.fijarPolitica(politicaId));
  }

  Future<bool> _guardar(Future<Result<void>> Function() accion) async {
    // Bloquea el doble guardado: ignora si ya hay uno en curso.
    if (!ref.mounted || state.guardando || state.cargando) return false;
    final uid = ref.read(identidadSesionProvider).asData?.value;
    if (uid == null) return false;
    final gen = _generacion;
    state = state.copiarCon(guardando: true, limpiarError: true);
    final r = await accion();
    if (!_vigente(gen, uid)) return false;
    if (r case Fallo(:final failure)) {
      state = state.copiarCon(guardando: false, error: failure);
      return false;
    }
    state = state.copiarCon(guardando: false);
    await cargar();
    return _vigente(gen, uid);
  }
}

final nutricionAdminControllerProvider =
    NotifierProvider<NutricionAdminController, NutricionAdminEstado>(
      NutricionAdminController.new,
    );
