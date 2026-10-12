import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../data/providers.dart';
import '../../../data/supabase/supabase_init.dart';

class WelcomeScreen extends ConsumerWidget {
  const WelcomeScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final connection = ref.watch(estadoConexionProvider).value;
    final ready =
        connection == EstadoConexion.conectado ||
        connection == EstadoConexion.sinRespuesta;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(32),
          children: [
            const SizedBox(height: 48),
            Image.asset(
              'assets/images/logo.webp',
              height: 160,
              semanticLabel: 'Portales Gym',
            ),
            Text(
              'Tu gimnasio contigo',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 32),
            Text(switch (connection) {
              null => 'Preparando tu sesión…',
              EstadoConexion.conectado => 'Listo para entrar',
              EstadoConexion.sinRespuesta =>
                'Sin conexión: puedes consultar tus planes guardados.',
              EstadoConexion.sinConfigurar => 'Falta configurar Supabase',
            }),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: ready ? () => context.go('/inicio') : null,
              child: const Text('Entrar'),
            ),
            OutlinedButton(
              onPressed: ready ? () => context.push('/maquinas') : null,
              child: const Text('Consultar una máquina sin sesión'),
            ),
            if (connection != null && connection != EstadoConexion.conectado)
              TextButton(
                onPressed: () => ref.invalidate(estadoConexionProvider),
                child: const Text('Reintentar conexión'),
              ),
          ],
        ),
      ),
    );
  }
}
