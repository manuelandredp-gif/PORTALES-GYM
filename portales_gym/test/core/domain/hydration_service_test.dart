import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/core/domain/domain.dart';

/// Portado de `tests/hydration.test.js` del MVP.
void main() {
  group('HydrationService', () {
    test('incrementa en vasos (250 ml) y botellas (500 ml)', () {
      var water = 0;
      water = HydrationService.addWater(water, 250);
      expect(water, 250);
      water = HydrationService.addWater(water, 500);
      expect(water, 750);
    });

    test('no permite valores negativos al restar', () {
      final water = HydrationService.addWater(100, -250);
      expect(water, 0);
    });

    test('no excede el tope seguro de 6000 ml', () {
      final water = HydrationService.addWater(5800, 500);
      expect(water, 6000);
    });

    test('porcentaje de cumplimiento sobre 3000 ml', () {
      expect(HydrationService.calculatePercentage(2250, 3000), 75);
    });

    test('no excede el 100%', () {
      expect(HydrationService.calculatePercentage(3500, 3000), 100);
    });

    test('el consejo es neutral, sin promesas médicas ni porcentajes', () {
      final consejo = HydrationService.getLocalHydrationAdvice();
      expect(consejo, contains('Tacna'));
      expect(consejo.contains('%'), isFalse);
      expect(consejo.contains('12'), isFalse);
    });
  });
}
