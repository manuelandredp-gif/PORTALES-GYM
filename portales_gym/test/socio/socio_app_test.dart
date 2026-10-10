import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portales_gym/data/supabase/supabase_init.dart';
import 'package:portales_gym/design_system/design_system.dart';
import 'package:portales_gym/socio/socio_app.dart';

void main() {
  setUpAll(() => AppTipografia.descargarFuentes = false);

  testWidgets('muestra el logo y el aviso de configuración pendiente', (tester) async {
    await tester.pumpWidget(const SocioApp(estadoConexion: EstadoConexion.sinConfigurar));

    expect(find.bySemanticsLabel('Portales Gym'), findsOneWidget);
    expect(find.text('Falta configurar Supabase'), findsOneWidget);

    // Sin conexión, el botón "Entrar" está desactivado.
    final entrar = tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Entrar'));
    expect(entrar.onPressed, isNull);
  });

  testWidgets('con conexión activa "Entrar" y muestra el estado conectado', (tester) async {
    await tester.pumpWidget(const SocioApp(estadoConexion: EstadoConexion.conectado));

    expect(find.text('Conectado a Supabase'), findsOneWidget);
    final entrar = tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Entrar'));
    expect(entrar.onPressed, isNotNull);
  });

  testWidgets('avisa cuando Supabase no responde', (tester) async {
    await tester.pumpWidget(const SocioApp(estadoConexion: EstadoConexion.sinRespuesta));

    expect(find.text('Supabase no responde'), findsOneWidget);
  });

  testWidgets('usa el tema oscuro con el amarillo del MVP', (tester) async {
    await tester.pumpWidget(const SocioApp(estadoConexion: EstadoConexion.conectado));

    final tema = Theme.of(tester.element(find.text('Tacna · Solo para socios')));
    expect(tema.brightness, Brightness.dark);
    expect(tema.colorScheme.primary, AppColores.acento);
    expect(tema.scaffoldBackgroundColor, AppColores.fondo);
  });
}
