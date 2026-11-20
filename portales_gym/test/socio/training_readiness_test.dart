import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/core/models/onboarding_draft.dart';
import 'package:portales_gym/design_system/design_system.dart';
import 'package:portales_gym/socio/features/onboarding/presentation/training_readiness_fields.dart';

import '../support/layout_previews.dart';

void main() {
  setUpAll(loadPreviewFonts);
  for (final scale in [1.0, 2.0]) {
    testWidgets(
      'experiencia y retorno independientes; formulario accesible $scale',
      (tester) async {
        tester.view.physicalSize = const Size(320, 740);
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        var draft = OnboardingDraft(answers: {'level': 'avanzado'});
        await tester.pumpWidget(
          MaterialApp(
            theme: TemaSocio.oscuro,
            home: Scaffold(
              body: SafeArea(
                child: StatefulBuilder(
                  builder: (_, setState) => SingleChildScrollView(
                    padding: const EdgeInsets.all(20),
                    child: TrainingReadinessFields(
                      draft: draft,
                      onChange: (key, value) =>
                          setState(() => draft = draft.change(key, value)),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        for (final value in [
          'Estoy retomando después de una pausa',
          '30 minutos',
        ]) {
          final option = find.text(value);
          await tester.scrollUntilVisible(
            option,
            250,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.ensureVisible(option);
          await tester.pumpAndSettle();
          await tester.tap(option);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }
        expect(draft.text('level'), 'avanzado');
        expect(draft.text('training_status'), 'returning');
        expect(draft.text('session_minutes'), '30');
        expect(draft.validateStep(4), isNull);
      },
    );
  }
}
