import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../data/providers.dart';
import '../../../data/supabase/supabase_init.dart';
import '../../../design_system/design_system.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) => const Scaffold(
    body: Stack(
      children: [
        Positioned.fill(
          child: GymBackdrop(image: GymImages.male, child: SizedBox.expand()),
        ),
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
              EstadoConexion.sinConfigurar =>
                'Tu gimnasio aún no ha habilitado el acceso.',
            },
            textAlign: TextAlign.start,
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
        const SizedBox(height: 12),
        TextButton.icon(
          onPressed: () => context.push('/informacion'),
          icon: const Icon(Icons.privacy_tip_outlined, size: 18),
          label: const Text('Privacidad y ayuda'),
        ),
        TextButton.icon(
          onPressed: () => context.push('/licencias'),
          icon: const Icon(Icons.info_outline, size: 18),
          label: const Text('Licencias de la aplicación'),
        ),
      ],
    );
  }
}

class _WelcomeHeading extends StatelessWidget {
  const _WelcomeHeading();
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(
              MobileStyle.of(context).cardRadius,
            ),
            child: Image.asset(
              'assets/images/logo.webp',
              height: 48,
              width: 48,
              fit: BoxFit.cover,
              semanticLabel: 'Portales Gym',
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ExcludeSemantics(
                  child: Text(
                    'Portales Gym',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Tu gimnasio contigo',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
      const SizedBox(height: 80),
      const _WelcomeStatement(),
    ],
  );
}

class _WelcomeStatement extends StatelessWidget {
  const _WelcomeStatement();
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        'Entrena a tu ritmo.',
        style: Theme.of(context).textTheme.displayLarge,
      ),
      const SizedBox(height: 16),
      Text(
        'Encuentra tu rutina, consulta tus comidas y registra cada avance.',
        style: Theme.of(context).textTheme.bodyMedium,
      ),
    ],
  );
}
