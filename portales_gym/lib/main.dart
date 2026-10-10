import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'data/supabase/supabase_init.dart';
import 'shared/config/app_config.dart';
import 'socio/socio_app.dart';

/// ENTRADA DE LA APP DEL SOCIO (Android, iOS; web para probar).
///
/// Ejecutar con la configuración del entorno:
///   flutter run --dart-define-from-file=config/dev.json
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final config = AppConfig.desdeEntorno();
  final estadoConexion = await iniciarSupabase(config);

  // Próximas semanas: base local (S5), Firebase/push (S8), Sentry (S8).

  runApp(ProviderScope(child: SocioApp(estadoConexion: estadoConexion)));
}
