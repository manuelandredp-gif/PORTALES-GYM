import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../shared/config/app_config.dart';

/// Resultado de intentar conectar con Supabase al arrancar.
enum EstadoConexion {
  /// Faltan las claves en `config/dev.json`.
  sinConfigurar,

  /// Supabase respondió correctamente.
  conectado,

  /// Hay claves, pero el servidor no respondió (sin internet, URL o clave incorrecta).
  sinRespuesta,
}

/// Inicializa el cliente de Supabase y verifica que el servidor responda.
///
/// Nunca lanza errores: si algo falla, devuelve el estado para que la app
/// lo muestre en pantalla en vez de cerrarse.
Future<EstadoConexion> iniciarSupabase(AppConfig config) async {
  if (!config.supabaseConfigurado) return EstadoConexion.sinConfigurar;

  try {
    await Supabase.initialize(
      url: config.supabaseUrl,
      publishableKey: config.supabasePublishableKey,
    );
  } catch (_) {
    return EstadoConexion.sinConfigurar;
  }
  try {
    // Supabase.initialize no se conecta a la red; este pedido sí lo hace.
    final respuesta = await http
        .get(
          Uri.parse('${config.supabaseUrl}/auth/v1/health'),
          headers: {'apikey': config.supabasePublishableKey},
        )
        .timeout(const Duration(seconds: 8));

    return respuesta.statusCode == 200
        ? EstadoConexion.conectado
        : EstadoConexion.sinRespuesta;
  } catch (_) {
    return EstadoConexion.sinRespuesta;
  }
}
