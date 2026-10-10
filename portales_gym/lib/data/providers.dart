import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../shared/config/app_config.dart';
import 'supabase/supabase_init.dart';

/// "El enchufe" de la app: aquí se decide qué implementación usa cada pantalla
/// (ARQUITECTURA.md §3.8.4). Las pruebas reemplazan estos providers con valores falsos.

/// Configuración del entorno (dev/prod) leída al compilar.
final appConfigProvider = Provider<AppConfig>((ref) => AppConfig.desdeEntorno());

/// Conexión con Supabase. Corre en segundo plano: la app se dibuja de inmediato
/// y muestra "Conectando…" mientras tanto, en vez de esperar antes de arrancar.
final estadoConexionProvider = FutureProvider<EstadoConexion>(
  (ref) => iniciarSupabase(ref.watch(appConfigProvider)),
);
