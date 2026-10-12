import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/core/domain/domain.dart';

/// Portado de `tests/value_objects.test.js` del MVP (mismos casos y mensajes).
void main() {
  group('WeightKg', () {
    test('acepta pesos biológicamente viables', () {
      final w = WeightKg(84.5);
      expect(w.value, 84.5);
      expect(w.format(), '84.5 kg');
    });

    test('rechaza pesos inferiores al límite seguro (20 kg)', () {
      expect(
        () => WeightKg(15),
        throwsA(
          predicate(
            (e) =>
                e is ArgumentError &&
                e.message.toString().contains(
                  'comprendido entre 20 kg y 400 kg',
                ),
          ),
        ),
      );
    });

    test('rechaza pesos superiores a 400 kg', () {
      expect(
        () => WeightKg(450),
        throwsA(
          predicate(
            (e) =>
                e is ArgumentError &&
                e.message.toString().contains(
                  'comprendido entre 20 kg y 400 kg',
                ),
          ),
        ),
      );
    });
  });

  group('Macros', () {
    test('calcula la suma calórica exacta (4*P + 4*C + 9*G)', () {
      final m = Macros(p: 170, c: 180, g: 62);
      // 170*4 + 180*4 + 62*9 = 680 + 720 + 558 = 1958
      expect(m.totalCalories, 1958);
      expect(m.format(), 'P 170g · C 180g · G 62g');
    });

    test('recorta valores negativos a cero', () {
      final m = Macros(p: -5, c: 10, g: -1);
      expect(m.p, 0);
      expect(m.c, 10);
      expect(m.g, 0);
    });
  });

  group('MemberCode', () {
    test('normaliza y formatea el carné para el torniquete', () {
      expect(MemberCode('PG 01 428').format(), 'PG · 01 · 428');
      expect(MemberCode('pg-01-428').format(), 'PG · 01 · 428');
    });

    test('rechaza códigos con formato inválido', () {
      expect(
        () => MemberCode('INVALID-CODE'),
        throwsA(
          predicate(
            (e) =>
                e is ArgumentError &&
                e.message.toString().contains('Código de socio no válido'),
          ),
        ),
      );
    });
  });
}
