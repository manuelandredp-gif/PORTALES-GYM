import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/providers.dart';
import '../data/supabase/supabase_init.dart';
import '../design_system/design_system.dart';
import 'admin_shell.dart';
import 'features/auth/admin_login_screen.dart';
import 'features/auth/rol_panel.dart';

/// Raíz visual del panel admin (Flutter Web). Aplica el tema del panel y decide,
/// con [_AdminGate], qué mostrar según la conexión, la sesión y el rol.
class AdminApp extends StatelessWidget {
  const AdminApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Portales Gym · Panel',
      debugShowCheckedModeBanner: false,
      theme: TemaAdmin.oscuro,
      home: const _AdminGate(),
    );
  }
}

/// Portero del panel. En orden:
/// 1) espera a que Supabase esté listo (sin eso no se puede leer la sesión);
/// 2) sin sesión → login;
/// 3) con sesión pero sin rol de staff → "sin acceso";
/// 4) staff → el panel.
class _AdminGate extends ConsumerWidget {
  const _AdminGate();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(sesionProvider, (_, next) {
      if (next.asData?.value == false) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (context.mounted) {
            Navigator.of(context).popUntil((route) => route.isFirst);
          }
        });
      }
    });
    final conexion = ref.watch(estadoConexionProvider);

    return conexion.when(
      loading: () => const _Cargando(),
      error: (_, _) => const _ErrorConexion(EstadoConexion.sinRespuesta),
      data: (estado) {
        if (estado != EstadoConexion.conectado) {
          return _ErrorConexion(estado);
        }

        final sesion = ref.watch(sesionProvider);
        return sesion.when(
          loading: () => const _Cargando(),
          error: (_, _) => const AdminLoginScreen(),
          data: (haySesion) {
            if (!haySesion) return const AdminLoginScreen();

            final rol = ref.watch(rolPanelProvider);
            return rol.when(
              loading: () => const _Cargando(),
              error: (_, _) => const _SinAcceso(errorAlLeerRol: true),
              data: (rolPanel) => rolPanel == null
                  ? const _SinAcceso()
                  : AdminShell(rol: rolPanel),
            );
          },
        );
      },
    );
  }
}

class _Cargando extends StatelessWidget {
  const _Cargando();

  @override
  Widget build(BuildContext context) =>
      const Scaffold(body: Center(child: CircularProgressIndicator()));
}

/// Falta configurar o el servidor no responde (mismos estados que la app del socio).
class _ErrorConexion extends StatelessWidget {
  const _ErrorConexion(this.estado);

  final EstadoConexion estado;

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final detalle = estado == EstadoConexion.sinConfigurar
        ? 'Completa SUPABASE_URL y SUPABASE_PUBLISHABLE_KEY en config/dev.json.'
        : 'Revisa tu internet y que la URL y la clave de config/dev.json sean correctas.';

    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Padding(
            padding: const EdgeInsets.all(AppEspaciado.xxl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.cloud_off, size: 48, color: AppColores.alerta),
                const SizedBox(height: AppEspaciado.m),
                Text(
                  'No se pudo conectar con Supabase',
                  style: textos.titleLarge,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppEspaciado.xs),
                Text(
                  detalle,
                  style: textos.bodyMedium,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// La cuenta no es staff (o no se pudo leer su rol). Ofrece cerrar sesión.
class _SinAcceso extends ConsumerWidget {
  const _SinAcceso({this.errorAlLeerRol = false});

  final bool errorAlLeerRol;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textos = Theme.of(context).textTheme;
    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Padding(
            padding: const EdgeInsets.all(AppEspaciado.xxl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.lock_outline,
                  size: 48,
                  color: AppColores.textoTenue,
                ),
                const SizedBox(height: AppEspaciado.m),
                Text(
                  errorAlLeerRol
                      ? 'No se pudo verificar tu acceso'
                      : 'Esta cuenta no tiene acceso al panel',
                  style: textos.titleLarge,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppEspaciado.xs),
                Text(
                  errorAlLeerRol
                      ? 'Vuelve a intentarlo; si sigue, revisa tu conexión.'
                      : 'El panel es solo para el personal del gimnasio.',
                  style: textos.bodyMedium,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppEspaciado.xl),
                if (errorAlLeerRol)
                  OutlinedButton(
                    onPressed: () => ref.invalidate(rolPanelProvider),
                    child: const Text('Reintentar'),
                  ),
                const SizedBox(height: AppEspaciado.s),
                TextButton(
                  onPressed: () =>
                      ref.read(authRepositoryProvider).cerrarSesion(),
                  child: const Text('Cerrar sesión'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
