import 'package:portales_gym/core/errors/result.dart';
import 'package:portales_gym/core/models/member_context.dart';
import 'package:portales_gym/core/models/onboarding_draft.dart';
import 'package:portales_gym/core/repositories/member_repository.dart';

class FakeMemberRepository implements MemberRepository {
  @override
  Future<void> synchronize() async {}
  FakeMemberRepository({MemberContext? context})
    : context =
          context ??
          MemberContext(
            id: 'member-a',
            gymId: 'gym-a',
            name: 'Ana',
            email: 'ana@test.example',
            role: 'socio',
            healthConsent: true,
            onboardingDone: false,
            membershipStart: DateTime(2020),
            membershipEnd: DateTime(2100),
            membershipStatus: 'activa',
          );
  MemberContext context;
  OnboardingDraft draft = OnboardingDraft();
  @override
  Future<Result<MemberContext>> loadContext() async => Exito(context);
  @override
  Future<Result<OnboardingDraft>> loadDraft() async => Exito(draft);
  @override
  Future<Result<void>> saveDraft(OnboardingDraft value) async {
    draft = value;
    return Result.ok();
  }

  @override
  Future<Result<void>> acceptHealthConsent() async => Result.ok();
  @override
  Future<Result<void>> completeOnboarding(OnboardingDraft value) async {
    draft = value.atStep(13);
    return Result.ok();
  }

  @override
  Future<Result<void>> updateProfile({
    required String name,
    required String phone,
  }) async => Result.ok();
}
