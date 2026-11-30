import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/core/domain/domain.dart';

/// Portado de `tests/metabolic.test.js` del MVP.
void main() {
  group('MetabolicCalculator', () {
    test('BMR hombre (caso Diego) = 1780', () {
      // 10*84.5 + 6.25*172 - 5*29 + 5 = 845 + 1075 - 145 + 5 = 1780
      final bmr = MetabolicCalculator.calculateBMR(
        peso: 84.5,
        talla: 172,
        edad: 29,
        sexo: 'M',
      );
      expect(bmr, 1780);
    });

    test('BMR mujer (caso Rosa) = 1267', () {
      // 610 + 987.5 - 170 - 161 = 1266.5 -> 1267
      final bmr = MetabolicCalculator.calculateBMR(
        peso: 61,
        talla: 158,
        edad: 34,
        sexo: 'F',
      );
      expect(bmr, 1267);
    });

    test('déficit fijo de 500 kcal para objetivo "grasa"', () {
      final plan = MetabolicCalculator.calculatePlan(
        peso: 84.5,
        talla: 172,
        edad: 29,
        sexo: 'M',
        act: 2,
        goal: 'grasa',
      );
      expect(plan.kcal, 1948);
      expect(plan.kcal, lessThan(2100));
      expect(plan.p, (84.5 * 2.0).round()); // 169 g
      expect(plan.g, (1947.5 * .25 / 9).round()); // 54 g: 25 % de la energía
      expect(plan.c, greaterThan(0));
    });

    test('superávit fijo de 300 kcal para objetivo "musculo"', () {
      final plan = MetabolicCalculator.calculatePlan(
        peso: 61,
        talla: 158,
        edad: 34,
        sexo: 'F',
        act: 2,
        goal: 'musculo',
      );
      expect(plan.kcal, 2041);
      expect(plan.p, (61 * 1.8).round()); // 110 g
      expect(plan.g, (2041.4375 * .25 / 9).round()); // 57 g: 25 % de la energía
    });

    test('lanza error con entradas biológicas inválidas', () {
      expect(
        () => MetabolicCalculator.calculateBMR(
          peso: -10,
          talla: 170,
          edad: 25,
          sexo: 'M',
        ),
        throwsA(
          predicate(
            (e) =>
                e is ArgumentError &&
                e.message.toString().contains(
                  'El peso debe ser un número positivo',
                ),
          ),
        ),
      );
      expect(
        () => MetabolicCalculator.calculateBMR(
          peso: 70,
          talla: 0,
          edad: 25,
          sexo: 'M',
        ),
        throwsA(
          predicate(
            (e) =>
                e is ArgumentError &&
                e.message.toString().contains(
                  'La talla debe ser un número positivo',
                ),
          ),
        ),
      );
    });

    test(
      'entradas no finitas lanzan ArgumentError (no revientan el cálculo)',
      () {
        for (final v in [double.infinity, double.nan]) {
          expect(
            () => MetabolicCalculator.calculateBMR(
              peso: v,
              talla: 170,
              edad: 25,
              sexo: 'M',
            ),
            throwsArgumentError,
          );
          expect(
            () => MetabolicCalculator.calculatePlan(
              peso: 70,
              talla: v,
              edad: 25,
              sexo: 'M',
            ),
            throwsArgumentError,
          );
        }
      },
    );

    test('rechaza sexo no reconocido y edad fraccionaria', () {
      expect(
        () => MetabolicCalculator.calculateBMR(
          peso: 70,
          talla: 170,
          edad: 29.5,
          sexo: 'M',
        ),
        throwsArgumentError,
      );
      expect(
        () => MetabolicCalculator.calculateBMR(
          peso: 70,
          talla: 170,
          edad: 29,
          sexo: 'otro',
        ),
        throwsArgumentError,
      );
      expect(
        () => MetabolicCalculator.calculatePlan(
          peso: 70,
          talla: 170,
          edad: 29,
          sexo: 'otro',
        ),
        throwsArgumentError,
      );
    });
  });
}
