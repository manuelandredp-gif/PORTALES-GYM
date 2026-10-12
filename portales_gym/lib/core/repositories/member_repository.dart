import '../errors/result.dart';
import '../models/member_context.dart';
import '../models/onboarding_draft.dart';

abstract interface class MemberRepository {
  Future<void> synchronize();
  Future<Result<MemberContext>> loadContext();
  Future<Result<void>> acceptHealthConsent();
  Future<Result<OnboardingDraft>> loadDraft();
  Future<Result<void>> saveDraft(OnboardingDraft draft);
  Future<Result<void>> completeOnboarding(OnboardingDraft draft);
  Future<Result<void>> updateProfile({
    required String name,
    required String phone,
  });
}
