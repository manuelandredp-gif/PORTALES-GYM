import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../data/providers.dart';
import '../../../../design_system/design_system.dart';
import '../../auth/application/auth_controller.dart';

/// Inicio PROVISIONAL (II.4): solo confirma la sesión y permite cerrarla.
/// La pantalla de inicio real (resumen, accesos) se construye en la Fase IV.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final correo = ref.read(authRepositoryProvider).correoActual;
    final textos = Theme.of(context).textTheme;

    Future<void> cerrarSesion() async {
      await ref.read(authControllerProvider.notifier).cerrarSesion();
      if (context.mounted) {
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Inicio')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppEspaciado.xxl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(),
              const Icon(Icons.check_circle, color: AppColores.exito, size: 56),
              const SizedBox(height: AppEspaciado.l),
              Text('¡Sesión iniciada!', style: textos.titleLarge, textAlign: TextAlign.center),
              if (correo != null) ...[
                const SizedBox(height: AppEspaciado.xs),
                Text(correo, style: textos.bodySmall, textAlign: TextAlign.center),
              ],
              const SizedBox(height: AppEspaciado.m),
              Text(
                'El inicio real llega en la Fase IV.',
                style: textos.bodySmall,
                textAlign: TextAlign.center,
              ),
              const Spacer(),
              BotonSecundario(
                texto: 'Cerrar sesión',
                icono: Icons.logout,
                onPressed: cerrarSesion,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
