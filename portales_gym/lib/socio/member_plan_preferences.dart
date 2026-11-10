import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/errors/failure.dart';
import '../core/errors/result.dart';
import '../core/models/onboarding_draft.dart';
import '../data/providers.dart';
import '../data/feature_providers.dart';

final memberPlanPreferencesProvider =
    AsyncNotifierProvider.autoDispose<MemberPlanPreferences, OnboardingDraft>(
      MemberPlanPreferences.new,
      retry: (_, _) => null,
    );

/// Read preferences without opening/mutating the questionnaire editor.
class MemberPlanPreferences extends AsyncNotifier<OnboardingDraft> {
  (String, String)? _scope;
  bool _saving = false;
  bool get _current {
    if (!ref.mounted) return false;
    final member = ref.read(memberContextProvider).value;
    return ref.mounted &&
        _scope == (member?.id, member?.gymId) &&
        ref.read(identidadSesionProvider).value == _scope?.$1;
  }

  @override
  Future<OnboardingDraft> build() async {
    final uid = await ref.watch(identidadSesionProvider.future);
    if (!ref.mounted || uid == null) throw const SesionNecesaria();
    final member = await ref.watch(memberContextProvider.future);
    if (!ref.mounted || uid != member.id) throw const SesionNecesaria();
    _scope = (member.id, member.gymId);
    final result = await ref.watch(memberRepositoryProvider).loadDraft();
    if (!_current) throw const SesionNecesaria();
    if (result.falloOnull != null) throw result.falloOnull!;
    return result.valorOnull!;
  }

  Future<Result<void>> saveWeightGoal(double? kg) async {
    final draft = state.value;
    if (!_current ||
        draft == null ||
        ref.read(memberContextProvider).value?.onboardingDone != true) {
      return const Fallo(SesionNecesaria());
    }
    if (_saving) {
      return const Fallo(DatosInvalidos('Espera a que termine el guardado.'));
    }
    if (kg != null && (!kg.isFinite || kg < 20 || kg > 400)) {
      return const Fallo(DatosInvalidos('Ingresa una meta entre 20 y 400 kg.'));
    }
    _saving = true;
    try {
      final next = draft.change('target_weight_kg', kg).atStep(13);
      final result = await ref.read(memberRepositoryProvider).saveDraft(next);
      if (!_current) return const Fallo(SesionNecesaria());
      if (result.esExito) state = AsyncData(next);
      return result;
    } finally {
      _saving = false;
    }
  }
}
