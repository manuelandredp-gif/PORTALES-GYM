import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/core/models/nutrition.dart';
import 'package:portales_gym/core/models/training.dart';
import 'package:portales_gym/socio/features/nutrition/nutrition_plan_review_panel.dart';
import 'package:portales_gym/socio/features/training/training_plan_review_panel.dart';

void main() {
  for (final scale in [1.0, 2.0]) {
    testWidgets(
      'plan explanations remain readable on a small phone at $scale',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        const routine = TrainingRoutine(
          id: 'r',
          title: 'Base',
          source: 'plantilla',
          days: [
            TrainingDay(
              id: 'd',
              name: 'General',
              index: 1,
              items: [
                TrainingItem(
                  id: 'i',
                  exerciseId: 'e',
                  name: 'Ejercicio',
                  sets: 2,
                  reps: 10,
                  restSeconds: 90,
                  instructions: '',
                  zone: 'pecho',
                ),
              ],
            ),
          ],
        );
        final plan = NutritionPlan.fromJson({
          'id': 'p',
          'kcal_target': 2000,
          'protein_g': 120,
          'carbs_g': 200,
          'fat_g': 60,
          'meals': [],
        });
        await tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(textScaler: TextScaler.linear(scale)),
              child: Scaffold(
                body: SingleChildScrollView(
                  child: Column(
                    children: [
                      const TrainingPlanReviewPanel(routine: routine),
                      NutritionPlanReviewPanel(plan: plan),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Cómo está distribuido tu entrenamiento'));
        await tester.pumpAndSettle();
        expect(
          find.textContaining('No equivale a una rutina completa'),
          findsOneWidget,
        );
        expect(find.text('Pecho: 1 sesión · 2 series/semana'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.ensureVisible(
          find.text('Tus platos frente a tu objetivo'),
        );
        await tester.tap(find.text('Tus platos frente a tu objetivo'));
        await tester.pumpAndSettle();
        expect(
          find.textContaining('No representa lo que has comido'),
          findsOneWidget,
        );
        expect(
          find.textContaining('Diferencia -2000.0 kcal (-100.0 %)'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );
  }
}
