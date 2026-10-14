import 'package:portales_gym/core/models/onboarding_draft.dart';
import 'package:portales_gym/socio/features/nutrition/nutrition_controller.dart';

import '../support/preview_repositories.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/data/feature_providers.dart';
import 'package:portales_gym/data/providers.dart';
import 'package:portales_gym/socio/features/onboarding/application/onboarding_controller.dart';

import '../support/fake_member_repository.dart';

void main() {
  test('Cerrar y reabrir el controlador recupera paso y respuestas', () async {
    final repo = FakeMemberRepository();
    var container = ProviderContainer(
      overrides: [
        memberRepositoryProvider.overrideWithValue(repo),
        identidadSesionProvider.overrideWith((ref) => Stream.value('member-a')),
      ],
    );
    var subscription = container.listen(
      onboardingControllerProvider,
      (_, _) {},
    );
    await container.read(onboardingControllerProvider.future);
    final controller = container.read(onboardingControllerProvider.notifier);
    controller.edit('goal', 'grasa');
    await controller.move(1);
    subscription.close();
    container.dispose();
    container = ProviderContainer(
      overrides: [
        memberRepositoryProvider.overrideWithValue(repo),
        identidadSesionProvider.overrideWith((ref) => Stream.value('member-a')),
      ],
    );
    subscription = container.listen(onboardingControllerProvider, (_, _) {});
    final state = await container.read(onboardingControllerProvider.future);
    expect(state.draft.step, 1);
    expect(state.draft.text('goal'), 'grasa');
    subscription.close();
    container.dispose();
  });
  test(
    'completed profile can review preferences without erasing answers',
    () async {
      final repo = FakeMemberRepository()
        ..draft = OnboardingDraft(
          step: 13,
          answers: {'goal': 'grasa', 'weight_kg': 80, 'days_per_week': 3},
        );
      final container = ProviderContainer(
        overrides: [
          memberRepositoryProvider.overrideWithValue(repo),
          identidadSesionProvider.overrideWith(
            (ref) => Stream.value('member-a'),
          ),
          nutritionRepositoryProvider.overrideWithValue(
            PreviewNutritionRepository(),
          ),
        ],
      );
      addTearDown(container.dispose);
      final subscription = container.listen(
        onboardingReviewProvider,
        (_, _) {},
      );
      addTearDown(subscription.close);
      final state = await container.read(onboardingReviewProvider.future);
      expect(state.draft.step, 1);
      expect(state.draft.text('goal'), 'grasa');
      expect(state.draft.answers['review_mode'], true);
      expect(state.draft.answers['workflow_version'], 2);
      container
          .read(onboardingReviewProvider.notifier)
          .edit('goal', 'tonificar');
      await Future<void>.delayed(Duration.zero);
      expect(repo.draft.text('goal'), 'tonificar');
    },
  );
}
