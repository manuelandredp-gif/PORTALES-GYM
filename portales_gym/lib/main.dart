import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'socio/socio_app.dart';
import 'shared/licenses/font_licenses.dart';

import 'dart:async';

import 'shared/diagnostics/private_diagnostics.dart';

/// ENTRADA DE LA APP DEL SOCIO (Android, iOS; web para probar).
///
/// Ejecutar con la configuración del entorno:
///   flutter run --dart-define-from-file=config/dev.json
///
/// No se espera nada antes de `runApp`: la primera pantalla aparece al instante y
/// la conexión con Supabase se verifica en segundo plano (data/providers.dart).
void main() {
  registerFontLicenses();
  runApp(const ProviderScope(child: SocioApp()));
  WidgetsBinding.instance.addPostFrameCallback((_) {
    unawaited(
      startPrivateDiagnostics(const String.fromEnvironment('SENTRY_DSN')),
    );
  });
}
