import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:http/http.dart' as http;

import '../../shared/config/app_config.dart';
import 'auth_deadline_client.dart';

/// Estado del cliente necesario para leer la sesión local al arrancar.
enum EstadoConexion {
  sinConfigurar,

  /// Cliente inicializado; no implica que el servidor esté disponible.
  conectado,

  /// Estado conservado para errores de conectividad de las pantallas.
  sinRespuesta,
}

/// Inicializa el SDK y restaura la sesión local sin esperar un health check.
///
/// Las operaciones reales informan sus propios errores de red. Consultar
/// `/auth/v1/health` aquí añadía hasta ocho segundos al login y la navegación,
/// incluso cuando la sesión ya estaba guardada en el dispositivo.
Future<EstadoConexion> iniciarSupabase(
  AppConfig config, {
  Future<void> Function(AppConfig)? inicializarCliente,
}) async {
  if (!config.supabaseConfigurado) return EstadoConexion.sinConfigurar;
  try {
    await (inicializarCliente ?? _inicializarCliente)(config);
    return EstadoConexion.conectado;
  } catch (_) {
    // El cliente no está disponible: no se permite leer una sesión inválida.
    return EstadoConexion.sinConfigurar;
  }
}

Future<void> _inicializarCliente(AppConfig config) async {
  await Supabase.initialize(
    url: config.supabaseUrl,
    publishableKey: config.supabasePublishableKey,
    httpClient: AuthDeadlineClient(http.Client()),
  );
}
