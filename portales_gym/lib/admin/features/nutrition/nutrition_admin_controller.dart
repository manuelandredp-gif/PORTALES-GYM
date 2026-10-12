import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/failure.dart';
import '../../../core/errors/result.dart';
import '../../../core/repositories/admin_nutrition_repository.dart';
import '../../../data/feature_providers.dart';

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

/// Carga y modifica la administración nutricional del gimnasio. Las escrituras
/// las rechaza el backend si el usuario no es owner/admin; la UI además oculta
/// los controles para coach.
class NutricionAdminController extends Notifier<NutricionAdminEstado> {
  AdminNutritionRepository get _repo => ref.read(adminNutritionRepositoryProvider);

  @override
  NutricionAdminEstado build() {
    Future.microtask(() {
      if (ref.mounted) cargar();
    });
    return const NutricionAdminEstado();
  }

  Future<void> cargar() async {
    if (!ref.mounted) return;
    state = state.copiarCon(cargando: true, limpiarError: true);
    final r = await _repo.cargar();
    if (!ref.mounted) return;
    switch (r) {
      case Exito(:final valor):
        state = NutricionAdminEstado(cargando: false, datos: valor);
      case Fallo(:final failure):
        state = state.copiarCon(cargando: false, error: failure);
    }
  }

  /// Cambia la habilitación de una receta y recarga. Devuelve `true` si guardó.
  Future<bool> alternarReceta(String recetaId, bool habilitada) async {
    return _guardar(() => _repo.habilitarReceta(recetaId, habilitada: habilitada));
  }

  /// Fija la política nutricional del gimnasio y recarga.
  Future<bool> fijarPolitica(String politicaId) async {
    return _guardar(() => _repo.fijarPolitica(politicaId));
  }

  Future<bool> _guardar(Future<Result<void>> Function() accion) async {
    if (!ref.mounted) return false;
    state = state.copiarCon(guardando: true, limpiarError: true);
    final r = await accion();
    if (!ref.mounted) return false;
    if (r case Fallo(:final failure)) {
      state = state.copiarCon(guardando: false, error: failure);
      return false;
    }
    state = state.copiarCon(guardando: false);
    await cargar();
    return true;
  }
}

final nutricionAdminControllerProvider =
    NotifierProvider<NutricionAdminController, NutricionAdminEstado>(
  NutricionAdminController.new,
);
