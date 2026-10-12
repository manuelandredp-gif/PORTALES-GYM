import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../data/providers.dart';
import '../../../data/supabase/supabase_init.dart';
import 'welcome_background.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) => const Scaffold(
    body: Stack(
      children: [
        Positioned.fill(child: WelcomeBackground()),
        SafeArea(child: _WelcomeViewport()),
      ],
    ),
  );
}

class _WelcomeViewport extends StatelessWidget {
  const _WelcomeViewport();

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: (constraints.maxHeight - 48).clamp(0, double.infinity),
        ),
        child: const Center(child: _WelcomeContent()),
      ),
    ),
  );
}

class _WelcomeContent extends ConsumerWidget {
  const _WelcomeContent();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final connection = ref.watch(estadoConexionProvider).value;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 420),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _WelcomeHeading(),
          const SizedBox(height: 28),
          Text(
            switch (connection) {
              null => 'Preparando tu sesión…',
              EstadoConexion.conectado => 'Listo para entrar',
              EstadoConexion.sinRespuesta =>
                'Sin conexión: puedes consultar tus planes guardados.',
              EstadoConexion.sinConfigurar => 'Falta configurar Supabase',
            },
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 28),
          _WelcomeActions(
            connection: connection,
            onRetry: () => ref.invalidate(estadoConexionProvider),
          ),
        ],
      ),
    );
  }
}

class _WelcomeActions extends StatelessWidget {
  const _WelcomeActions({required this.connection, required this.onRetry});
  final EstadoConexion? connection;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final ready =
        connection == EstadoConexion.conectado ||
        connection == EstadoConexion.sinRespuesta;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton(
          onPressed: ready ? () => context.go('/inicio') : null,
          style: FilledButton.styleFrom(padding: const EdgeInsets.all(16)),
          child: const Text('Entrar', textAlign: TextAlign.center),
        ),
        const SizedBox(height: 16),
        OutlinedButton(
          onPressed: ready ? () => context.push('/maquinas') : null,
          style: OutlinedButton.styleFrom(padding: const EdgeInsets.all(16)),
          child: const Text(
            'Consultar una máquina sin sesión',
            textAlign: TextAlign.center,
          ),
        ),
        if (connection != null && connection != EstadoConexion.conectado) ...[
          const SizedBox(height: 12),
          TextButton(
            onPressed: onRetry,
            child: const Text('Reintentar conexión'),
          ),
        ],
      ],
    );
  }
}

class _WelcomeHeading extends StatelessWidget {
  const _WelcomeHeading();

  @override
  Widget build(BuildContext context) => Column(
    children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Image.asset(
          'assets/images/logo.webp',
          height: 144,
          width: 144,
          fit: BoxFit.cover,
          semanticLabel: 'Portales Gym',
        ),
      ),
      const SizedBox(height: 24),
      Text(
        'Tu gimnasio contigo',
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.headlineMedium,
      ),
      const SizedBox(height: 12),
      Text(
        'Entrena, progresa y alcanza tus objetivos.',
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.bodyMedium
            ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
      ),
    ],
  );
}
