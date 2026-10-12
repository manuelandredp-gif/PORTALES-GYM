import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/repositories/auth_repository.dart';
import '../core/repositories/perfil_repository.dart';
import '../core/repositories/socios_repository.dart';
import '../shared/config/app_config.dart';
import 'repositories/supabase_auth_repository.dart';
import 'repositories/supabase_perfil_repository.dart';
import 'repositories/supabase_socios_repository.dart';
import 'supabase/supabase_init.dart';

/// "El enchufe" de la app: aquí se decide qué implementación usa cada pantalla
/// (ARQUITECTURA.md §3.8.4). Las pruebas reemplazan estos providers con valores falsos.

/// Configuración del entorno (dev/prod) leída al compilar.
final appConfigProvider = Provider<AppConfig>(
  (ref) => AppConfig.desdeEntorno(),
);

/// Conexión con Supabase. Corre en segundo plano: la app se dibuja de inmediato
/// y muestra "Conectando…" mientras tanto, en vez de esperar antes de arrancar.
final estadoConexionProvider = FutureProvider<EstadoConexion>(
  (ref) => iniciarSupabase(ref.watch(appConfigProvider)),
);

/// Repositorio de autenticación. Usa el cliente de Supabase ya inicializado
/// (solo se lee una vez que la conexión está lista). Las pruebas lo reemplazan.
final authRepositoryProvider = Provider<AuthRepository>((ref) {
  final base = Uri.tryParse(ref.watch(appConfigProvider).publicAppUrl);
  return SupabaseAuthRepository(
    Supabase.instance.client,
    recoveryRedirect:
        base != null &&
            base.scheme == 'https' &&
            !base.host.contains('TU-DOMINIO')
        ? base.resolve('/nueva-clave').toString()
        : null,
  );
});

/// `true` si hay sesión iniciada. Reacciona a login/logout para redirigir.
final sesionProvider = StreamProvider<bool>((ref) async* {
  final connection = await ref.watch(estadoConexionProvider.future);
  if (connection == EstadoConexion.sinConfigurar) {
    yield false;
    return;
  }
  final repo = ref.watch(authRepositoryProvider);
  yield repo.haySesion;
  yield* repo.cambiosSesion;
});

/// Identidad autenticada: también cambia cuando dos cuentas tienen sesión.
final identidadSesionProvider = StreamProvider<String?>((ref) async* {
  final connection = await ref.watch(estadoConexionProvider.future);
  if (connection == EstadoConexion.sinConfigurar) {
    yield null;
    return;
  }
  final repo = ref.watch(authRepositoryProvider);
  yield repo.userId;
  await for (final _ in repo.cambiosSesion) {
    yield repo.userId;
  }
});

/// Perfil del usuario con sesión (hoy solo el rol). Lo usa el panel admin para
/// verificar que quien entra sea staff. Las pruebas lo reemplazan.
final perfilRepositoryProvider = Provider<PerfilRepository>(
  (ref) => SupabasePerfilRepository(Supabase.instance.client),
);

/// Socios del gimnasio para la tabla del panel admin. Las pruebas lo reemplazan.
final sociosRepositoryProvider = Provider<SociosRepository>(
  (ref) => SupabaseSociosRepository(Supabase.instance.client),
);
