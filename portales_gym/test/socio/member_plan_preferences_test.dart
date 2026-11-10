import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/core/errors/failure.dart';
import 'package:portales_gym/core/errors/result.dart';
import 'package:portales_gym/core/models/member_context.dart';
import 'package:portales_gym/core/models/onboarding_draft.dart';
import 'package:portales_gym/data/providers.dart';
import 'package:portales_gym/data/feature_providers.dart';
import 'package:portales_gym/socio/member_plan_preferences.dart';

import '../support/fake_member_repository.dart';

class _Repository extends FakeMemberRepository {
  Completer<Result<void>>? pending;
  Failure? failure;
  int writes = 0;
  @override
  Future<Result<void>> saveDraft(OnboardingDraft value) async {
    writes++;
    if (pending != null) return pending!.future;
    if (failure != null) return Fallo(failure!);
    return super.saveDraft(value);
  }
}

void main() {
  const member = MemberContext(
    id: 'member-a',
    gymId: 'gym-a',
    name: 'Ana',
    email: '',
    role: 'socio',
    onboardingDone: true,
    healthConsent: true,
  );
  test('reads without touching draft, validates and preserves answers when saving/clearing', () async {
    final repo = _Repository()
      ..draft = OnboardingDraft(
        step: 13,
        answers: {
          'goal': 'musculo',
          'pantry': ['arroz'],
          'training_schedule': {'1': 'noche'},
        },
      );
    final container = ProviderContainer.test(
      overrides: [
        identidadSesionProvider.overrideWith((_) => Stream.value('member-a')),
        memberContextProvider.overrideWith((_) async => member),
        memberRepositoryProvider.overrideWithValue(repo),
      ],
    );
    container.listen(memberPlanPreferencesProvider, (_, _) {});
    await container.read(memberPlanPreferencesProvider.future);
    expect(repo.writes, 0);
    final notifier = container.read(memberPlanPreferencesProvider.notifier);
    expect(
      (await notifier.saveWeightGoal(double.infinity)).falloOnull,
      isA<DatosInvalidos>(),
    );
    expect(repo.writes, 0);
    expect((await notifier.saveWeightGoal(85)).esExito, isTrue);
    expect(repo.draft.list('pantry'), ['arroz']);
    expect(repo.draft.number('target_weight_kg'), 85);
    expect(repo.draft.step, 13);
    repo.failure = const NoSePudoGuardar();
    expect((await notifier.saveWeightGoal(90)).esExito, isFalse);
    expect(
      container
          .read(memberPlanPreferencesProvider)
          .value
          ?.number('target_weight_kg'),
      85,
    );
    repo.failure = null;
    expect((await notifier.saveWeightGoal(null)).esExito, isTrue);
    expect(repo.draft.number('target_weight_kg'), isNull);
  });
  test(
    'late save response after gym changes never republishes previous scope',
    () async {
      var current = member;
      final repo = _Repository()
        ..draft = OnboardingDraft(step: 13)
        ..pending = Completer<Result<void>>();
      final container = ProviderContainer.test(
        overrides: [
          identidadSesionProvider.overrideWith((_) => Stream.value('member-a')),
          memberContextProvider.overrideWith((_) async => current),
          memberRepositoryProvider.overrideWithValue(repo),
        ],
      );
      container.listen(memberPlanPreferencesProvider, (_, _) {});
      await container.read(memberPlanPreferencesProvider.future);
      final saving = container
          .read(memberPlanPreferencesProvider.notifier)
          .saveWeightGoal(80);
      current = const MemberContext(
        id: 'member-a',
        gymId: 'other',
        name: 'Ana',
        email: '',
        role: 'socio',
        onboardingDone: true,
      );
      container.invalidate(memberContextProvider);
      await container.read(memberContextProvider.future);
      repo.pending!.complete(Result.ok());
      expect((await saving).falloOnull, isA<SesionNecesaria>());
    },
  );
}
