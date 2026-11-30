import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../data/feature_providers.dart';
import '../../../../design_system/design_system.dart';
import '../../auth/member_sign_out.dart';
import '../application/onboarding_controller.dart';
import 'onboarding_fields.dart';
import 'onboarding_visuals.dart';

class OnboardingScreen extends ConsumerWidget {
  const OnboardingScreen({super.key, this.editing = false});
  final bool editing;
  AsyncNotifierProvider<OnboardingController, OnboardingState>
  get controllerProvider =>
      editing ? onboardingReviewProvider : onboardingControllerProvider;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(controllerProvider);
    final current = state.value;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Portales Gym'),
        actions: [
          IconButton(
            tooltip: 'Privacidad y ayuda',
            onPressed: () => context.push('/informacion'),
            icon: const Icon(Icons.privacy_tip_outlined),
          ),
          IconButton(
            tooltip: 'Continuar después',
            onPressed: current?.saving == true
                ? null
                : () => _leave(context, ref),
            icon: const Icon(Icons.close),
          ),
        ],
      ),
      body: state.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(
          child: FilledButton(
            onPressed: () => ref.invalidate(controllerProvider),
            child: const Text('Reintentar cuestionario'),
          ),
        ),
        data: (current) => MobilePage(
          // Cada paso empieza arriba; sin clave, el desplazamiento del paso anterior se conserva.
          key: ValueKey(current.draft.step),
          children: [
            QuestionHero(
              step: current.draft.step,
              position:
                  current.draft.visibleSteps.indexOf(current.draft.step) + 1,
              total: current.draft.visibleSteps.length,
            ),
            if (current.complete)
              _PlanStatus(current: current)
            else
              ExcludeFocus(
                excluding: current.saving,
                child: AbsorbPointer(
                  absorbing: current.saving,
                  child: [2, 7, 10, 11, 12].contains(current.draft.step)
                      ? MobileFeaturePanel(
                          child: OnboardingFields(
                            draft: current.draft,
                            onChange: (key, value) => ref
                                .read(controllerProvider.notifier)
                                .edit(key, value),
                          ),
                        )
                      : OnboardingFields(
                          draft: current.draft,
                          onChange: (key, value) => ref
                              .read(controllerProvider.notifier)
                              .edit(key, value),
                        ),
                ),
              ),
            const SizedBox(height: 24),
            CajaError(mensaje: current.error),
            const SizedBox(height: 16),
            if (!current.complete)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const ExcludeSemantics(
                    child: Icon(Icons.lock_outline, size: 18),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Tus respuestas son privadas. Puedes salir y retomar tu borrador.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
      bottomNavigationBar: current == null
          ? null
          : _QuestionActions(current: current, editing: editing),
    );
  }

  /// Editando desde el perfil vuelve atrás. La primera vez no hay app sin
  /// cuestionario (la redirección lo exige): se ofrece guardar y cerrar sesión.
  Future<void> _leave(BuildContext context, WidgetRef ref) async {
    if (editing) {
      context.canPop() ? context.pop() : context.go('/perfil');
      return;
    }
    final signOut = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Tu avance está guardado'),
        content: const Text(
          'Para usar la app necesitas terminar el cuestionario. Puedes cerrar sesión y continuar donde quedaste cuando vuelvas a entrar.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Cerrar sesión'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Seguir respondiendo'),
          ),
        ],
      ),
    );
    if (signOut == true) await signOutMember(ref);
  }
}

class _QuestionActions extends ConsumerWidget {
  const _QuestionActions({required this.current, this.editing = false});
  final bool editing;
  AsyncNotifierProvider<OnboardingController, OnboardingState>
  get controllerProvider =>
      editing ? onboardingReviewProvider : onboardingControllerProvider;
  final OnboardingState current;
  @override
  Widget build(BuildContext context, WidgetRef ref) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: MobileStyle.of(context).pageInset,
          vertical: 12,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FilledButton(
              onPressed: current.saving
                  ? null
                  : current.complete
                  ? () {
                      ref.invalidate(memberContextProvider);
                      context.go('/inicio');
                    }
                  : () async {
                      FocusScope.of(context).unfocus();
                      final controller = ref.read(controllerProvider.notifier);
                      if (current.draft.step >= 12) {
                        await controller.finish();
                      } else {
                        await controller.move(1);
                      }
                      if (!context.mounted) return;
                      final result = ref.read(controllerProvider).value;
                      if (result?.error != null && result?.complete != true) {
                        ScaffoldMessenger.of(
                          context,
                        ).showSnackBar(SnackBar(content: Text(result!.error!)));
                      }
                    },
              child: Text(
                current.saving
                    ? 'Guardando…'
                    : current.complete
                    ? 'Ir al inicio'
                    : current.draft.step >= 12
                    ? 'Preparar mi plan'
                    : 'Continuar',
                textAlign: TextAlign.center,
              ),
            ),
            if (current.draft.step > 0 && !current.complete) ...[
              const SizedBox(height: 8),
              TextButton(
                onPressed: current.saving
                    ? null
                    : () => unawaited(
                        ref.read(controllerProvider.notifier).move(-1),
                      ),
                child: const Text('Anterior'),
              ),
            ],
          ],
        ),
      ),
    ),
  );
}

class _PlanStatus extends StatelessWidget {
  const _PlanStatus({required this.current});
  final OnboardingState current;
  @override
  Widget build(BuildContext context) => MobileFeaturePanel(
    child: Column(
      children: [
        ListTile(
          leading: const Icon(Icons.fitness_center),
          title: const Text('Tu entrenamiento'),
          subtitle: Text(
            current.trainingReady == true
                ? 'Rutina preparada'
                : 'Pendiente de preparar o revisar',
          ),
        ),
        const Divider(),
        ListTile(
          leading: const Icon(Icons.restaurant_outlined),
          title: const Text('Tu alimentación'),
          subtitle: Text(
            current.nutritionReady == true
                ? 'Plan de comidas preparado'
                : 'Pendiente de preparar o revisar',
          ),
        ),
      ],
    ),
  );
}
