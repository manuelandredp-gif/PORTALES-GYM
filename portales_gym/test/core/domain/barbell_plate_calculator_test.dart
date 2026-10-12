import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/core/domain/domain.dart';

/// Portado de `tests/plate_calculator.test.js` del MVP.
void main() {
  group('BarbellPlateCalculator', () {
    test('solo la barra de 20 kg', () {
      final res = BarbellPlateCalculator.calculate(20);
      expect(res.isOnlyBar, true);
      expect(res.platesPerSide, isEmpty);
      expect(res.message, contains('Solo la barra'));
    });

    test('60 kg → 1 disco de 20 kg por lado', () {
      final res = BarbellPlateCalculator.calculate(60);
      expect(res.isOnlyBar, false);
      expect(res.platesPerSide.length, 1);
      expect(res.platesPerSide[0].plate, 20);
      expect(res.platesPerSide[0].count, 1);
      expect(res.platesPerSide[0].color, '#F2D307');
      expect(res.remainderKg, 0);
    });

    test('140 kg → 2x25 + 1x10 por lado', () {
      final res = BarbellPlateCalculator.calculate(140);
      expect(res.isOnlyBar, false);
      expect(res.remainderKg, 0);

      final p25 = res.platesPerSide.firstWhere((p) => p.plate == 25);
      expect(p25.count, 2);
      expect(p25.color, '#F2D307');

      final p10 = res.platesPerSide.firstWhere((p) => p.plate == 10);
      expect(p10.count, 1);
      expect(p10.color, '#38E1FF');
    });

    test('61 kg → sobrante notificado', () {
      final res = BarbellPlateCalculator.calculate(61);
      expect(res.remainderKg, greaterThan(0));
      expect(res.message, contains('Sobran'));
    });

    test('entradas no finitas o fuera de rango no cuelgan (infinito/NaN/negativo/enorme)', () {
      for (final v in [
        double.infinity,
        double.negativeInfinity,
        double.nan,
        -50,
        50000,
      ]) {
        final res = BarbellPlateCalculator.calculate(v);
        expect(
          res.isOnlyBar,
          true,
          reason: 'entrada inválida $v debe dar "solo la barra"',
        );
        expect(res.platesPerSide, isEmpty);
      }
    });
  });
}
