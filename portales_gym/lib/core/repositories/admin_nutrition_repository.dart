import '../errors/result.dart';

/// Una receta de la biblioteca global, con su estado de habilitación en ESTE
/// gimnasio (por defecto habilitada si el gimnasio no la ha tocado).
class RecetaGimnasio {
  const RecetaGimnasio({
    required this.id,
    required this.nombre,
    required this.tiposComida,
    required this.kcal,
    required this.proteinaG,
    required this.carbohidratosG,
    required this.grasaG,
    required this.nutrientesCompletos,
    required this.habilitada,
  });

  final String id;
  final String nombre;
  final List<String> tiposComida;
  final num kcal;
  final num proteinaG;
  final num carbohidratosG;
  final num grasaG;

  /// `false` si algún ingrediente no tiene nutrientes revisados.
  final bool nutrientesCompletos;

  /// Habilitada para este gimnasio.
  final bool habilitada;

  RecetaGimnasio copiarCon({bool? habilitada}) => RecetaGimnasio(
        id: id,
        nombre: nombre,
        tiposComida: tiposComida,
        kcal: kcal,
        proteinaG: proteinaG,
        carbohidratosG: carbohidratosG,
        grasaG: grasaG,
        nutrientesCompletos: nutrientesCompletos,
        habilitada: habilitada ?? this.habilitada,
      );
}

/// Una política nutricional global (versionada) que el gimnasio puede elegir.
class PoliticaNutricion {
  const PoliticaNutricion({
    required this.id,
    required this.etiqueta,
    required this.version,
  });

  final String id;
  final String etiqueta;
  final int version;
}

/// Todo lo que necesita la pantalla de administración nutricional del gimnasio.
class NutricionAdminDatos {
  const NutricionAdminDatos({
    required this.politicas,
    required this.politicaActual,
    required this.recetas,
  });

  final List<PoliticaNutricion> politicas;

  /// `id` de la política elegida por el gimnasio, o `null` si no hay ninguna.
  final String? politicaActual;
  final List<RecetaGimnasio> recetas;
}

/// Administración nutricional POR GIMNASIO: elegir política vigente y
/// habilitar/deshabilitar recetas de la biblioteca global, sin reescribir los
/// valores globales. Solo owner/admin pueden escribir (lo exige el backend).
abstract interface class AdminNutritionRepository {
  /// Carga políticas activas, la política del gimnasio y las recetas con su
  /// estado de habilitación.
  Future<Result<NutricionAdminDatos>> cargar();

  /// Habilita o deshabilita una receta para este gimnasio (owner/admin).
  Future<Result<void>> habilitarReceta(String recetaId, {required bool habilitada});

  /// Fija la política nutricional vigente del gimnasio (owner/admin).
  Future<Result<void>> fijarPolitica(String politicaId);
}
