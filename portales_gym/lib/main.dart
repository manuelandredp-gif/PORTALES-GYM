import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'socio/socio_app.dart';

/// ENTRADA DE LA APP DEL SOCIO (Android, iOS; web para probar).
///
/// Ejecutar con la configuración del entorno:
///   flutter run --dart-define-from-file=config/dev.json
///
/// No se espera nada antes de `runApp`: la primera pantalla aparece al instante y
/// la conexión con Supabase se verifica en segundo plano (data/providers.dart).
void main() {
  _registrarLicenciasDeLetras();
  runApp(const ProviderScope(child: SocioApp()));
}

/// Las letras incluidas usan la licencia SIL OFL, que exige mostrar su texto.
/// Aparecen en la pantalla de licencias de Flutter (Perfil → Licencias, Fase VIII).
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
