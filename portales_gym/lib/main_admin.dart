import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'admin/admin_app.dart';
import 'shared/licenses/font_licenses.dart';

import 'dart:async';

import 'shared/diagnostics/private_diagnostics.dart';

/// ENTRADA DEL PANEL ADMIN (Flutter Web).
///
/// Ejecutar con la configuración del entorno:
///   flutter run -d chrome -t lib/main_admin.dart --dart-define-from-file=config/dev.json
///
/// Comparte el proyecto con la app del socio (`main.dart`); solo cambia la raíz
/// visual (AdminApp) y que el acceso está restringido al staff.
void main() {
  registerFontLicenses();
  runApp(const ProviderScope(child: AdminApp()));
  WidgetsBinding.instance.addPostFrameCallback((_) {
    unawaited(
      startPrivateDiagnostics(const String.fromEnvironment('SENTRY_DSN')),
    );
  });
}
