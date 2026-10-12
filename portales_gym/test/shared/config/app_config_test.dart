import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/shared/config/app_config.dart';
import 'package:portales_gym/shared/config/entorno.dart';

AppConfig _config({
  String url = 'https://abc.supabase.co',
  String clave = 'clave-real',
}) => AppConfig(
  entorno: Entorno.dev,
  supabaseUrl: url,
  supabasePublishableKey: clave,
  sentryDsn: '',
);

void main() {
  group('AppConfig.supabaseConfigurado', () {
    test('es true con URL https y clave real', () {
      expect(_config().supabaseConfigurado, isTrue);
    });

    test('es false con los valores de ejemplo de config/example.json', () {
      final config = _config(
        url: 'https://TU-PROYECTO.supabase.co',
        clave: 'PEGA-AQUI-LA-PUBLISHABLE-KEY',
      );
      expect(config.supabaseConfigurado, isFalse);
    });

    test('es false si falta la URL o la clave', () {
      expect(_config(url: '').supabaseConfigurado, isFalse);
      expect(_config(clave: '').supabaseConfigurado, isFalse);
    });

    test('es false si la URL no es https', () {
      expect(
        _config(url: 'http://abc.supabase.co').supabaseConfigurado,
        isFalse,
      );
    });
  });

  test('Entorno.desdeTexto reconoce prod y usa dev por defecto', () {
    expect(Entorno.desdeTexto('prod'), Entorno.prod);
    expect(Entorno.desdeTexto('PROD'), Entorno.prod);
    expect(Entorno.desdeTexto('dev'), Entorno.dev);
    expect(Entorno.desdeTexto('cualquier cosa'), Entorno.dev);
  });
}
