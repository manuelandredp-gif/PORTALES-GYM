import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'admin/admin_app.dart';

/// ENTRADA DEL PANEL ADMIN (Flutter Web).
///
/// Ejecutar con la configuración del entorno:
///   flutter run -d chrome -t lib/main_admin.dart --dart-define-from-file=config/dev.json
///
/// Comparte el proyecto con la app del socio (`main.dart`); solo cambia la raíz
/// visual (AdminApp) y que el acceso está restringido al staff.
void main() {
  _registrarLicenciasDeLetras();
  runApp(const ProviderScope(child: AdminApp()));
}

/// Las letras incluidas usan la licencia SIL OFL, que exige mostrar su texto.
void _registrarLicenciasDeLetras() {
  LicenseRegistry.addLicense(() async* {
    for (final (familia, archivo) in const [
      ('Inter', 'assets/fonts/OFL-Inter.txt'),
      ('Big Shoulders', 'assets/fonts/OFL-BigShoulders.txt'),
    ]) {
      yield LicenseEntryWithLineBreaks([familia], await rootBundle.loadString(archivo));
    }
  });
}
