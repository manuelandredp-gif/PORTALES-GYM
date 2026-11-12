import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/core/models/onboarding_draft.dart';
import 'package:portales_gym/data/feature_providers.dart';
import 'package:portales_gym/data/providers.dart';
import 'package:portales_gym/socio/features/onboarding/application/onboarding_controller.dart';

import '../support/fake_member_repository.dart';

void main() {
  test('new drafts require an explicit whole-day activity choice', () async {
    final repo = FakeMemberRepository();
    final container = ProviderContainer(
      overrides: [
        memberRepositoryProvider.overrideWithValue(repo),
        identidadSesionProvider.overrideWith((_) => Stream.value('member-a')),
      ],
    );
    addTearDown(container.dispose);
    final subscription = container.listen(
      onboardingControllerProvider,
      (_, _) {},
    );
    addTearDown(subscription.close);
    final state = await container.read(onboardingControllerProvider.future);
    expect(state.draft.activityError, isNotNull);
    final controller = container.read(onboardingControllerProvider.notifier);
    controller.edit('days_per_week', 7);
    expect(
      container
          .read(onboardingControllerProvider)
          .value!
          .draft
          .number('activity_factor'),
      isNull,
    );
    controller.edit('activity_factor', 1.375);
    expect(
      container.read(onboardingControllerProvider).value!.draft.activityError,
      isNull,
    );
    for (var days = 1; days <= 7; days++) {
      controller.edit('days_per_week', days);
      expect(
        container
            .read(onboardingControllerProvider)
            .value!
            .draft
            .number('activity_factor'),
        1.375,
      );
    }
  });
  test('legacy values are preserved, and invalid confirmation cannot pass', () {
    final legacy = OnboardingDraft(answers: {'activity_factor': 1.55});
    expect(legacy.activityError, isNull);
    final reviewing = legacy.change('activity_choice_required', true);
    expect(reviewing.activityError, isNotNull);
    expect(reviewing.number('activity_factor'), 1.55);
    expect(reviewing.change('activity_manual', true).activityError, isNull);
    expect(
      reviewing
          .change('activity_manual', true)
          .change('activity_factor', double.nan)
          .activityError,
      isNotNull,
    );
  });
}
