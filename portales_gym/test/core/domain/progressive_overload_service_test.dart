import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/core/domain/domain.dart';

/// Portado de `tests/progressive_overload.test.js` del MVP.
void main() {
  group('ProgressiveOverloadService', () {
    test('todas "Fácil" → incrementa la carga', () {
      final res = ProgressiveOverloadService.evaluateProgression(
        currentKg: 60,
        sets: const [
          SerieRegistrada(done: true, rpe: 'Fácil'),
          SerieRegistrada(done: true, rpe: 'Fácil'),
          SerieRegistrada(done: true, rpe: 'Fácil'),
        ],
      );
      expect(res.action, ProgresionAccion.aumentar);
      expect(res.nextWeightKg, greaterThan(60));
      expect(res.recommendationText, contains('sube a'));
    });

    test('alguna "Al límite" → mantiene la carga', () {
      final res = ProgressiveOverloadService.evaluateProgression(
        currentKg: 140,
        sets: const [
          SerieRegistrada(done: true, rpe: 'Justo'),
          SerieRegistrada(done: true, rpe: 'Al límite'),
          SerieRegistrada(done: true, rpe: 'Al límite'),
        ],
      );
      expect(res.action, ProgresionAccion.mantener);
      expect(res.nextWeightKg, 140);
      expect(res.recommendationText, contains('Llegaste al límite'));
    });

    test('sin series completadas → sugerencia y acción "ninguna"', () {
      final res = ProgressiveOverloadService.evaluateProgression(currentKg: 50);
      expect(res.action, ProgresionAccion.ninguna);
      expect(res.recommendationText, isEmpty);
      // 50 + max(2.5, 2.0) = 52.5
      expect(res.nextWeightKg, 52.5);
    });
  });
}
