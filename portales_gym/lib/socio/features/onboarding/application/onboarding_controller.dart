import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/models/onboarding_draft.dart';
import '../../../../core/errors/failure.dart';
import '../../../../data/feature_providers.dart';
import '../../../../data/providers.dart';
import '../../training/training_providers.dart';
import '../../nutrition/nutrition_controller.dart';

class OnboardingState {
  const OnboardingState({
    required this.draft,
    this.saving = false,
    this.error,
    this.complete = false,
    this.trainingReady,
    this.nutritionReady,
  });
  final OnboardingDraft draft;
  final bool saving, complete;
  final bool? trainingReady, nutritionReady;
  final String? error;
}

class OnboardingController extends AsyncNotifier<OnboardingState> {
  int _generacion = 0;
  String? _uid;
  bool _vigente(int gen) =>
      ref.mounted &&
      gen == _generacion &&
      _uid != null &&
      ref.read(identidadSesionProvider).asData?.value == _uid;

  @override
  Future<OnboardingState> build() async {
    final gen = ++_generacion;
    final uid = await ref.watch(identidadSesionProvider.future);
    if (!ref.mounted || gen != _generacion || uid == null) {
      throw const SesionNecesaria();
    }
    _uid = uid;
    final result = await ref.watch(memberRepositoryProvider).loadDraft();
    if (result.falloOnull != null) throw result.falloOnull!;
    return OnboardingState(draft: result.valorOnull!);
  }

  void edit(String key, Object? value) {
    final current = state.value;
    if (current == null || current.saving) return;
    state = AsyncData(OnboardingState(draft: current.draft.change(key, value)));
    // Guardado inmediato: también conserva lo editado antes de cambiar de paso.
    unawaited(_persistEdit(state.value!.draft));
  }

  Future<void> _persistEdit(OnboardingDraft draft) async {
    final gen = _generacion;
    final result = await ref.read(memberRepositoryProvider).saveDraft(draft);
    if (!_vigente(gen) || result.esExito) return;
    final current = state.value;
    if (current != null) {
      state = AsyncData(
        OnboardingState(
          draft: current.draft,
          error: result.falloOnull?.mensaje,
        ),
      );
    }
  }

  Future<void> move(int delta) async {
    final gen = _generacion;
    final current = state.value;
    if (current == null || current.saving) return;
    final error = delta > 0
        ? current.draft.validateStep(current.draft.step)
        : null;
    if (error != null) {
      state = AsyncData(OnboardingState(draft: current.draft, error: error));
      return;
    }
    final draft = current.draft.atStep(
      (current.draft.step + delta).clamp(0, 12),
    );
    state = AsyncData(OnboardingState(draft: current.draft, saving: true));
    final result = await ref.read(memberRepositoryProvider).saveDraft(draft);
    if (!_vigente(gen)) return;
    state = AsyncData(
      OnboardingState(
        draft: result.esExito ? draft : current.draft,
        error: result.falloOnull?.mensaje,
      ),
    );
  }

  Future<void> finish() async {
    final gen = _generacion;
    final current = state.value;
    if (current == null || current.saving) return;
    final error = current.draft.validateAll();
    if (error != null) {
      state = AsyncData(OnboardingState(draft: current.draft, error: error));
      return;
    }
    state = AsyncData(OnboardingState(draft: current.draft, saving: true));
    final result = await ref
        .read(memberRepositoryProvider)
        .completeOnboarding(current.draft);
    if (!_vigente(gen)) return;
    bool? trainingReady, nutritionReady;
    String? planError;
    if (result.esExito) {
      final plans = await Future.wait([
        ref.read(trainingRepositoryProvider).generateRoutine(),
        ref.read(nutritionRepositoryProvider).generatePlan(),
      ]);
      if (!_vigente(gen)) return;
      trainingReady = plans[0].esExito;
      nutritionReady = plans[1].esExito;
      final failures = [
        if (!trainingReady) 'Rutina: ${plans[0].falloOnull!.mensaje}',
        if (!nutritionReady) 'Alimentación: ${plans[1].falloOnull!.mensaje}',
      ];
      if (failures.isNotEmpty) {
        planError = 'Tus respuestas están guardadas. ${failures.join(' ')}';
      }
      ref.invalidate(routineProvider);
      ref.invalidate(nutritionControllerProvider);
    }
    state = AsyncData(
      OnboardingState(
        draft: result.esExito ? current.draft.atStep(13) : current.draft,
        complete: result.esExito,
        trainingReady: trainingReady,
        nutritionReady: nutritionReady,
        error: result.falloOnull?.mensaje ?? planError,
      ),
    );
  }
}

final onboardingControllerProvider =
    AsyncNotifierProvider.autoDispose<OnboardingController, OnboardingState>(
      OnboardingController.new,
    );
