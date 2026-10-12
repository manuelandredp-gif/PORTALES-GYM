import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/models/onboarding_draft.dart';
import '../../../../design_system/design_system.dart';
import '../application/onboarding_controller.dart';
import 'onboarding_fields.dart';

class OnboardingScreen extends ConsumerWidget {
  const OnboardingScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(onboardingControllerProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Tu plan personal')),
      body: state.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(
          child: FilledButton(
            onPressed: () => ref.invalidate(onboardingControllerProvider),
            child: const Text('No se pudo cargar. Reintentar'),
          ),
        ),
        data: (current) => SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 620),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  LinearProgressIndicator(
                    value: (current.draft.step + 1) / 14,
                    semanticsLabel: 'Paso ${current.draft.step + 1} de 14',
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Paso ${current.draft.step + 1} de 14',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    OnboardingDraft.steps[current.draft.step],
                    style: Theme.of(context).textTheme.headlineLarge,
                  ),
                  const SizedBox(height: 24),
                  ExcludeFocus(
                    excluding: current.saving,
                    child: AbsorbPointer(
                      absorbing: current.saving,
                      child: OnboardingFields(
                        draft: current.draft,
                        onChange: (key, value) => ref
                            .read(onboardingControllerProvider.notifier)
                            .edit(key, value),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  CajaError(mensaje: current.error),
                  if (current.complete)
                    FilledButton(
                      onPressed: () => context.go('/inicio'),
                      child: const Text('Ir al inicio'),
                    )
                  else
                    Row(
                      children: [
                        if (current.draft.step > 0)
                          Expanded(
                            child: OutlinedButton(
                              onPressed: current.saving
                                  ? null
                                  : () => unawaited(
                                      ref
                                          .read(
                                            onboardingControllerProvider
                                                .notifier,
                                          )
                                          .move(-1),
                                    ),
                              child: const Text('Anterior'),
                            ),
                          ),
                        if (current.draft.step > 0) const SizedBox(width: 12),
                        Expanded(
                          child: FilledButton(
                            onPressed: current.saving
                                ? null
                                : () => unawaited(
                                    current.draft.step >= 12
                                        ? ref
                                              .read(
                                                onboardingControllerProvider
                                                    .notifier,
                                              )
                                              .finish()
                                        : ref
                                              .read(
                                                onboardingControllerProvider
                                                    .notifier,
                                              )
                                              .move(1),
                                  ),
                            child: Text(
                              current.saving
                                  ? 'Guardando…'
                                  : current.draft.step >= 12
                                  ? 'Guardar y preparar mi plan'
                                  : 'Continuar',
                            ),
                          ),
                        ),
                      ],
                    ),
                  const SizedBox(height: 12),
                  const Text(
                    'Guardamos tu borrador mientras avanzas. Para finalizar necesitas conexión.',
                  ),
                  const SizedBox(height: 32),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
