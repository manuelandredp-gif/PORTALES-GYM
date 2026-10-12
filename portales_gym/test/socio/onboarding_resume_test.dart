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
}
