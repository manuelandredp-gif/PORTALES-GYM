/// Un grupo de discos iguales por lado de la barra.
class GrupoDiscos {
  const GrupoDiscos({
    required this.plate,
    required this.count,
    required this.color,
    required this.stack,
  });

  /// Peso del disco en kg.
  final double plate;

  /// Cuántos de este disco por lado.
  final int count;

  /// Color del disco (hex del MVP) para la vista.
  final String color;

  /// Alturas virtuales para dibujar la pila (una por disco).
  final List<int> stack;
}

/// Resultado del cálculo de discos.
class CargaBarra {
  const CargaBarra({
    required this.platesPerSide,
    required this.remainderKg,
    required this.message,
    required this.isOnlyBar,
  });

  /// Discos por lado, del más pesado al más ligero.
  final List<GrupoDiscos> platesPerSide;

  /// Kilos que no se pudieron cubrir con los discos disponibles.
  final double remainderKg;

  /// Mensaje para mostrar.
  final String message;

  /// `true` si solo se usa la barra.
  final bool isOnlyBar;
}

/// Distribuye los discos de una barra olímpica para una carga total.
///
/// Portado de `src/domain/services/barbellplatecalculator.js`, conservando los
/// discos disponibles, la tolerancia (0.001) y los colores por peso.
abstract final class BarbellPlateCalculator {
  static const double barbellWeightKg = 20;
  static const List<double> availablePlatesKg = [25, 20, 15, 10, 5, 2.5, 1.25];

  /// Peso total máximo razonable (evita cálculos absurdos y bucles largos).
  static const double maxTotalKg = 1000;

  /// Calcula los discos por lado para [totalKg] (incluye la barra de 20 kg).
  ///
  /// Corrección respecto al MVP: valida que la entrada sea **finita** y esté en
  /// rango. El JS original no lo hacía, así que `Infinity` provocaba un bucle
  /// infinito en el reparto de discos. Aquí una entrada no finita, menor que la
  /// barra o mayor que [maxTotalKg] devuelve "solo la barra" sin colgarse.
  static CargaBarra calculate(num totalKg) {
    final total = totalKg.toDouble();

    if (!total.isFinite || total < barbellWeightKg || total > maxTotalKg) {
      return CargaBarra(
        platesPerSide: const [],
        remainderKg: 0,
        message: 'Solo la barra de ${barbellWeightKg.toInt()} kg.',
        isOnlyBar: true,
      );
    }

    if (total == barbellWeightKg) {
      return CargaBarra(
        platesPerSide: const [],
        remainderKg: 0,
        message: 'Solo la barra olímpica de ${barbellWeightKg.toInt()} kg.',
        isOnlyBar: true,
      );
    }

    var perSide = (total - barbellWeightKg) / 2;
    final platesPerSide = <GrupoDiscos>[];

    for (final plate in availablePlatesKg) {
      var count = 0;
      while (perSide >= plate - 0.001) {
        perSide = double.parse((perSide - plate).toStringAsFixed(3));
        count++;
      }
      if (count > 0) {
        final color = plate >= 20
            ? '#F2D307'
            : plate >= 10
            ? '#38E1FF'
            : '#8a8a90';
        final altura = (38 + plate * 2.6).round();
        platesPerSide.add(
          GrupoDiscos(
            plate: plate,
            count: count,
            color: color,
            stack: List<int>.filled(count, altura),
          ),
        );
      }
    }

    final remainderTotal = double.parse((perSide * 2).toStringAsFixed(2));
    final message = remainderTotal > 0.01
        ? 'Sobran $remainderTotal kg: ajusta al disco más cercano.'
        : 'Barra de ${barbellWeightKg.toInt()} kg + estos discos por lado:';

    return CargaBarra(
      platesPerSide: platesPerSide,
      remainderKg: remainderTotal,
      message: message,
      isOnlyBar: false,
    );
  }
}
