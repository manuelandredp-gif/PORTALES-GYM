import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Flutter's complete package notices, with Spanish navigation labels.
/// License texts themselves retain their original wording.
class AppLicensesPage extends StatelessWidget {
  const AppLicensesPage({super.key});

  @override
  Widget build(BuildContext context) => Localizations.override(
    context: context,
    delegates: const [_LicenseLabelsDelegate()],
    child: const LicensePage(applicationName: 'Portales Gym'),
  );
}

class _LicenseLabels extends DefaultMaterialLocalizations {
  const _LicenseLabels();
  @override
  String get licensesPageTitle => 'Licencias';
  @override
  String get backButtonTooltip => 'Volver';
  @override
  String get closeButtonTooltip => 'Cerrar';
  @override
  String licensesPackageDetailText(int licenseCount) =>
      licenseCount == 1 ? '1 licencia' : '$licenseCount licencias';
}

class _LicenseLabelsDelegate
    extends LocalizationsDelegate<MaterialLocalizations> {
  const _LicenseLabelsDelegate();
  @override
  bool isSupported(Locale locale) => true;
  @override
  Future<MaterialLocalizations> load(Locale locale) =>
      SynchronousFuture(const _LicenseLabels());
  @override
  bool shouldReload(_LicenseLabelsDelegate old) => false;
}
