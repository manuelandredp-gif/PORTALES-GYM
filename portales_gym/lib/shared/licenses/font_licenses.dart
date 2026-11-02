import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Read only when the user opens licenses; no startup I/O or network request.
Stream<LicenseEntry> bundledFontLicenses() async* {
  for (final (family, asset) in const [
    ('Inter', 'assets/fonts/OFL-Inter.txt'),
    ('Big Shoulders', 'assets/fonts/OFL-BigShoulders.txt'),
  ]) {
    yield LicenseEntryWithLineBreaks([
      family,
    ], await rootBundle.loadString(asset));
  }
}

void registerFontLicenses() => LicenseRegistry.addLicense(bundledFontLicenses);
