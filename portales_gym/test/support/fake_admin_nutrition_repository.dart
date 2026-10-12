import 'dart:async';

import 'package:portales_gym/core/errors/failure.dart';
import 'package:portales_gym/core/errors/result.dart';
import 'package:portales_gym/core/repositories/admin_nutrition_repository.dart';

/// Repositorio de nutrición admin falso para pruebas. Registra las escrituras,
/// permite inyectar fallos y, en modo [manual], controlar cuándo responde cada
/// `cargar` (para probar respuestas tardías / cambio de sesión).
class FakeAdminNutritionRepository implements AdminNutritionRepository {
  FakeAdminNutritionRepository({
    NutricionAdminDatos? datos,
    this.falloEscritura,
    this.manual = false,
  }) : datos = datos ?? _demo();

  NutricionAdminDatos datos;

  /// Si no es null, toda escritura falla con este Failure.
  final Failure? falloEscritura;

  /// Si es true, cada `cargar` devuelve un future que la prueba resuelve.
  final bool manual;

  final List<Completer<Result<NutricionAdminDatos>>> cargasPendientes = [];
  int cargas = 0;
  final List<({String recetaId, bool habilitada})> toggles = [];
  final List<String> politicasFijadas = [];

  @override
  Future<Result<NutricionAdminDatos>> cargar() {
    cargas++;
    if (manual) {
      final c = Completer<Result<NutricionAdminDatos>>();
      cargasPendientes.add(c);
      return c.future;
    }
    return Future.value(Exito(datos));
  }

  @override
  Future<Result<void>> habilitarReceta(
    String recetaId, {
    required bool habilitada,
  }) async {
    toggles.add((recetaId: recetaId, habilitada: habilitada));
    final f = falloEscritura;
    if (f != null) return Fallo(f);
    datos = NutricionAdminDatos(
      politicas: datos.politicas,
      politicaActual: datos.politicaActual,
      recetas: [
        for (final r in datos.recetas)
          r.id == recetaId ? r.copiarCon(habilitada: habilitada) : r,
      ],
    );
    return Result.ok();
  }

  @override
  Future<Result<void>> fijarPolitica(String politicaId) async {
    politicasFijadas.add(politicaId);
    final f = falloEscritura;
    if (f != null) return Fallo(f);
    datos = NutricionAdminDatos(
      politicas: datos.politicas,
      politicaActual: politicaId,
      recetas: datos.recetas,
    );
    return Result.ok();
  }

  static NutricionAdminDatos _demo() => const NutricionAdminDatos(
        politicas: [
          PoliticaNutricion(id: 'pol_v1', etiqueta: 'Estándar', version: 1),
          PoliticaNutricion(id: 'pol_v2', etiqueta: 'Conservadora', version: 2),
        ],
        politicaActual: 'pol_v1',
        recetas: [
          RecetaGimnasio(
            id: 'r1',
            nombre: 'Avena con huevos',
            tiposComida: ['desayuno'],
            kcal: 520,
            proteinaG: 30,
            carbohidratosG: 60,
            grasaG: 15,
            nutrientesCompletos: true,
            habilitada: true,
          ),
          RecetaGimnasio(
            id: 'r2',
            nombre: 'Pollo con arroz',
            tiposComida: ['almuerzo'],
            kcal: 640,
            proteinaG: 50,
            carbohidratosG: 70,
            grasaG: 12,
            nutrientesCompletos: true,
            habilitada: true,
          ),
        ],
      );
}
