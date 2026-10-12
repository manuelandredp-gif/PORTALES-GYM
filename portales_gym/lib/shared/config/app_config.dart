import 'entorno.dart';

/// Configuración de la app según el entorno.
///
/// Los valores llegan al compilar con `--dart-define-from-file=config/dev.json`
/// (o `prod.json`). Así las claves nunca quedan escritas en el código ni en Git.
class AppConfig {
  const AppConfig({
    required this.entorno,
    required this.supabaseUrl,
    required this.supabasePublishableKey,
    required this.sentryDsn,
    this.publicAppUrl = '',
  });

  /// Lee los valores definidos al compilar.
  factory AppConfig.desdeEntorno() => AppConfig(
    entorno: Entorno.desdeTexto(
      const String.fromEnvironment('ENTORNO', defaultValue: 'dev'),
    ),
    supabaseUrl: const String.fromEnvironment('SUPABASE_URL'),
    supabasePublishableKey: const String.fromEnvironment(
      'SUPABASE_PUBLISHABLE_KEY',
    ),
    sentryDsn: const String.fromEnvironment('SENTRY_DSN'),
    publicAppUrl: const String.fromEnvironment('PUBLIC_APP_URL'),
  );

  final Entorno entorno;
  final String supabaseUrl;
  final String supabasePublishableKey;
  final String sentryDsn;
  final String publicAppUrl;

  /// `false` si faltan las claves o siguen los valores de ejemplo de `config/example.json`.
  bool get supabaseConfigurado =>
      supabaseUrl.startsWith('https://') &&
      !supabaseUrl.contains('TU-PROYECTO') &&
      supabasePublishableKey.isNotEmpty &&
      !supabasePublishableKey.startsWith('PEGA-AQUI');
}
